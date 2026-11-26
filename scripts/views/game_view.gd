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
const CodexPage = preload("res://scripts/views/codex_page.gd")
const PAGE_NAMES := {"expedition": "远征", "roster": "居所", "camp": "营地", "pvp": "对战", "settings": "设置", "achievements": "成就", "almanac": "营地历书", "codex": "图鉴"}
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
signal export_save_requested(path: String)
signal import_save_requested(path: String)
var surface_effects: Node
var motion_feedback: Node
var ui_audio: Node
var _resource_values := {}
var presentation: Dictionary = {}
var camp_progress := {"fraction": 0.0, "remaining": 0.0}
var _expedition_active := false
var _expedition_settled := false
var _expedition_fraction := -1.0
var _expedition_hint := ""
var window_mode := WindowMode.new()
var floating_status: PanelContainer
var dragging_camp_time := false
var camp_dock: Control
var expedition: VBoxContainer
var pages := {}
var nav := {}
var bookmark_buttons := {}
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
var _roster_drawer_pinned := false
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
var codex_page: Control
var codex_dot: Panel
var codex_entry: Button
var roster_lore_button: Button
var restore_available := false
var backup_info := {}
var fps_cap := 60
var master_volume := 100
var _last_nonzero_volume := 100
var _last_chime_ms := 0
var ui_sfx_enabled := true
var _dragging_volume := false
var climate_chronicle := {"phenomena": [], "terms": []}
## 工坊的"材料栏"：合并到场景化界面时丢掉了，这里用兼容层补回来（见 _build_forge_materials）。
## 秘银也列在里面——它是货币不是材料线，只在顶栏出现的话玩家不知道去哪攒。
var forge_materials: Container
## 大厅面板：还没入队的那批人（名字/职业/天赋都是本局掷的）。
var lobby_rows: VBoxContainer
var lobby_header: Button
var lobby_signature := ""
## 居所详情里的天赋块（见 _build_talent_block）。只读：天赋随人固定，没有刷新入口。
var talent_block: VBoxContainer
var talent_rows: BoxContainer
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
		# Prefer the first owned hero instead of an unimplemented catalog placeholder.
		for hero in presentation.catalog:
			var mid := str(hero.id)
			var vid := str(hero.get("visual_id", ""))
			if visual_members.has(vid) and bool(presentation.members.get(mid, {}).get("owned", false)):
				selected_visual = vid
				selected_hero = mid
				break
		if selected_visual.is_empty():
			for vid in visual_members:
				var mid := str(visual_members[vid])
				if bool(presentation.members.get(mid, {}).get("owned", false)):
					selected_visual = str(vid)
					selected_hero = mid
					break
		if selected_visual.is_empty():
			selected_visual = str(character_library.roles("Humans")[0].id)
	if not presentation.members.has(selected_hero):
		selected_hero = str(presentation.catalog[0].id) if not presentation.catalog.is_empty() else ""
	_refresh()

func update_progress(progress: Dictionary) -> void:
	camp_progress = progress.duplicate(true)
	_sync_dock_progress()
	if window_mode.compact:
		_update_floating()
	if refs.has("camp_progress") and active_page == "camp":
		pages.camp.update_progress(camp_progress)

func _sync_dock_progress() -> void:
	if camp_dock == null:
		return
	var yield_hint := ""
	if presentation.has("camp"):
		var camp: Dictionary = presentation.camp
		yield_hint = "金币 +%d · 木材 +%d" % [int(camp.get("gold_per_tick", 0)), int(camp.get("wood_per_tick", 0))]
	camp_dock.set_camp_progress(float(camp_progress.get("fraction", 0.0)), float(camp_progress.get("remaining", 0.0)), yield_hint)

func _sync_dock_expedition() -> void:
	if camp_dock == null:
		return
	var viewing_expedition := management_window != null and management_window.visible and active_page == "expedition"
	camp_dock.set_expedition_status(_expedition_active, _expedition_settled and not viewing_expedition, _expedition_fraction, _expedition_hint)


func _ready() -> void:
	_bind_scene()
	_build_extras()
	surface_effects = preload("res://scripts/views/ui_surface_effects.gd").new()
	add_child(surface_effects)
	surface_effects.configure(self)
	ui_audio = preload("res://scripts/views/ui_audio.gd").new()
	ui_audio.name = "UIAudio"
	add_child(ui_audio)
	motion_feedback = Motion.new()
	motion_feedback.name = "InterfaceMotion"
	add_child(motion_feedback)
	motion_feedback.audio = ui_audio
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
	pages.camp.recruit_requested.connect(func(id: String): action_requested.emit("recruit", id))
	pages.camp.inspect_requested.connect(_inspect_lobby_candidate)
	if pages.camp.has_signal("npc_interact_requested"):
		pages.camp.npc_interact_requested.connect(func(npc_id: String, verb: String):
			action_requested.emit("npc_interact", "%s@%s" % [npc_id, verb]))
	if pages.camp.has_signal("npc_codex_requested"):
		pages.camp.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id, "camp"))
	pages.camp.sound_requested.connect(func(kind: String):
		if ui_audio != null:
			ui_audio.play(kind, -15.0))
	if pages.has("roster") and pages.roster.has_signal("floor_audio_requested"):
		pages.roster.floor_audio_requested.connect(func(kind: String):
			if ui_audio != null:
				ui_audio.play(kind, -16.0))
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.character_clicked.connect(_on_hall_character_clicked)
		pages.roster.hall_stage.empty_clicked.connect(_on_hall_empty_clicked)
		pages.roster.hall_stage.floor_changed.connect(func(_idx: int, _total: int):
			if active_page == "roster" and refs.has("roster_browser") and refs.roster_browser.has_method("is_drawer_open") and refs.roster_browser.is_drawer_open():
				_roster_drawer_pinned = false
				refs.roster_browser.set_drawer_open(false, true))
	if refs.has("roster_browser"):
		if refs.roster_browser.has_signal("tab_audio_requested"):
			refs.roster_browser.tab_audio_requested.connect(func(kind: String):
				if ui_audio != null:
					ui_audio.play(kind, -17.0))
		refs.roster_browser.drawer_closed.connect(func():
			_roster_drawer_pinned = false
			if ui_audio != null:
				ui_audio.play("paper", -18.0))
	pages.almanac.bind_window(refs.management_surface.get_node("WeatherSky"), refs.management_surface.get_node("CardRain"), refs.get("close_window"))
	if pages.almanac.has_signal("page_turned"):
		pages.almanac.page_turned.connect(func(_kind: String):
			if ui_audio != null:
				ui_audio.play("paper", -15.0))
	if refs.has("camp_backdrop") and pages.camp.has_method("bind_backdrop"):
		pages.camp.bind_backdrop(refs.camp_backdrop)
	if refs.has("close_window") and pages.camp.has_method("bind_window_chrome"):
		pages.camp.bind_window_chrome(refs.close_window)
	if pages.camp.has_method("set_character_library"):
		pages.camp.set_character_library(character_library)
	floating_status = $FloatingStatus
	management_window = $ManagementWindow
	dialog_window = $ConfirmationWindow
	modal = $ConfirmationWindow/ConfirmationDialog
	expedition = pages.expedition.get_node("ExpeditionPreparation")
	nav = camp_dock.nav
	refs.restore_dock.pressed.connect(_set_concealed.bind(false))
	floating_status.drag_requested.connect(func(): window_mode.drag(get_window()))
	floating_status.expand_requested.connect(_set_compact.bind(false))
	if floating_status.has_signal("hide_requested"):
		floating_status.hide_requested.connect(_set_concealed.bind(true))
	if floating_status.has_signal("camp_requested"):
		floating_status.camp_requested.connect(_toggle_navigate.bind("camp"))
	if floating_status.has_signal("almanac_requested"):
		floating_status.almanac_requested.connect(_toggle_navigate.bind("almanac"))
	if floating_status.has_signal("storehouse_requested"):
		floating_status.storehouse_requested.connect(_open_storehouse_from_dock)
	floating_status.expedition_requested.connect(_toggle_navigate.bind("expedition"))
	floating_status.settings_requested.connect(_toggle_navigate.bind("settings"))
	floating_status.quit_requested.connect(_request_quit)
	management_window.visibility_changed.connect(_sync_portrait_playback)
	management_window.close_requested.connect(_close_management)
	refs.management_surface.input_received.connect(_handle_input)
	if refs.has("window_drag_strip"):
		refs.window_drag_strip.gui_input.connect(_drag_management_window)
	if refs.has("close_window"):
		refs.close_window.pressed.connect(_close_management)
	refs.management.gui_input.connect(_drag_management_window)
	var battle_hud: Control = expedition.battle_layer.hud
	battle_hud.mouse_default_cursor_shape = Control.CURSOR_MOVE
	battle_hud.gui_input.connect(_drag_management_window)
	refs.toast.get_node("MessageTimer").timeout.connect(func():
		expedition.battle_layer.battle_notice.hide())
	var toast_box := StyleBoxFlat.new()
	toast_box.bg_color = Color("faf4e6f5")
	toast_box.set_border_width_all(1)
	toast_box.border_color = Color(0.18, 0.13, 0.08, 0.22)
	toast_box.set_corner_radius_all(3)
	toast_box.shadow_color = Color(0.08, 0.05, 0.03, 0.30)
	toast_box.shadow_size = 10
	toast_box.shadow_offset = Vector2(0, 4)
	toast_box.content_margin_left = 18.0
	toast_box.content_margin_right = 16.0
	toast_box.content_margin_top = 7.0
	toast_box.content_margin_bottom = 7.0
	refs.toast.add_theme_stylebox_override("normal", toast_box)
	refs.toast.add_theme_color_override("font_color", UI.INK)
	refs.toast.draw.connect(func():
		var ts: Vector2 = refs.toast.size
		if ts.x > 16.0 and ts.y > 8.0:
			refs.toast.draw_rect(Rect2(2.0, 0.0, ts.x - 4.0, 1.0), Color(1.0, 0.99, 0.96, 0.90))
			refs.toast.draw_rect(Rect2(0.0, 3.0, 3.0, ts.y - 6.0), UI.SEAL))
	refs.home.pressed.connect(_return_to_camp)
	refs.camp_shortcut.pressed.connect(_toggle_navigate.bind("camp"))
	for key in nav:
		if key != "forge":nav[key].pressed.connect(_toggle_navigate.bind(key))
	if camp_dock.has_signal("storehouse_requested"):
		camp_dock.storehouse_requested.connect(_open_storehouse_from_dock)
	if camp_dock.has_signal("npc_clicked"):
		camp_dock.npc_clicked.connect(_open_neighbor_from_dock)
	if camp_dock.has_signal("dock_snap_requested"):
		camp_dock.dock_snap_requested.connect(_snap_dock_to_bottom)
	_make_dock_drag_handle(refs.dock_drag)
	camp_dock.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not event.double_click and event.position.y < camp_dock.TOP and (modal == null or not modal.visible):
			if not camp_dock.is_resource_strip_point(event.position):
				window_mode.drag(get_window()))
	floating_status.activity_changed.connect(func(active: bool, fraction: float, title: String, description: String):
		_expedition_active = active
		_expedition_fraction = fraction
		_expedition_hint = "%s · %s" % [title, description] if not description.is_empty() else title
		if active:
			_expedition_settled = false
		_sync_dock_expedition())
	expedition.settlement_state_changed.connect(func(waiting: bool):
		_expedition_settled = waiting
		if is_instance_valid(floating_status) and floating_status.has_method("set_expedition_settled"):
			floating_status.set_expedition_settled(waiting)
		_sync_dock_expedition())
	refs.compact_dock.pressed.connect(_set_compact.bind(true))
	refs.hide_dock.pressed.connect(_set_concealed.bind(true))
	# 真隐藏之后窗口不在了，恢复入口只剩系统托盘 —— 托盘点一下就回到营地。
	window_mode.restore_requested.connect(_set_concealed.bind(false))
	refs.save.pressed.connect(_emit_save)
	refs.quit.pressed.connect(_request_quit)
	expedition.party_slot_requested.connect(func(id, slot):
		action_requested.emit("party_slot", "%s@%d@%d" % [id, slot, expedition.selected_team]))
	expedition.party_remove_requested.connect(func(id):
		var team := int(expedition.selected_team)
		action_requested.emit("party", id if team == 0 else "%s@%d" % [id, team]))
	expedition.sound_requested.connect(func(kind: String, vol: float):
		if ui_audio != null:
			ui_audio.play(kind, vol))
	expedition.battle_layer.visibility_changed.connect(_sync_expedition_frame)
	# 战斗结算仍可跳转到完整的旅团整备页。
	expedition.team_selection_requested.connect(func(): _open_party_management(expedition.selected_team))
	expedition.party_member_requested.connect(func(id): _open_party_management(expedition.selected_team, id))
	expedition.codex_monster_requested.connect(func(visual_id: String): open_codex_entry("monsters", visual_id, "expedition"))
	refs.filter.item_selected.connect(_filter_roster)
	refs.search.text_changed.connect(func(_text): _refresh_roster(); _keep_selection_visible())
	refs.upgrade.pressed.connect(_upgrade_selected)
	refs.forge.pressed.connect(_forge_selected)
	refs.camp_upgrade.pressed.connect(_perform.bind("camp"))
	refs.ui_scale.item_selected.connect(func(index): window_mode.set_scale(SCALE_OPTIONS[index]); _save_settings())
	refs.reset_windows.pressed.connect(window_mode.reset_layout)
	refs.pinned.toggled.connect(func(enabled): window_mode.set_pinned(management_window, enabled); _save_settings())
	refs.motion.toggled.connect(func(_enabled): _sync_portrait_playback(); _save_settings())
	dialog_window.close_requested.connect(_close_modal)
	modal.input_received.connect(_handle_input)
	if modal.has_signal("drag_requested"):
		modal.drag_requested.connect(func(): window_mode.drag(dialog_window))
	if modal.has_signal("close_requested"):
		modal.close_requested.connect(_close_modal)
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
		if pages.camp.has_method("open_drawer"):
			pages.camp.open_drawer("store"))
	if refs.roster_browser.has_signal("camp_expand_requested"):
		refs.roster_browser.camp_expand_requested.connect(func():
			_navigate("camp")
			if pages.camp.has_method("open_drawer"):
				pages.camp.open_drawer("expansion"))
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
	_build_codex_panel()
	_build_roster_lore_link()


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
	talent_rows = HBoxContainer.new()
	talent_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talent_rows.add_theme_constant_override("separation", 12)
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
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 4)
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
	talent_attempt.text = ""
	talent_attempt.tooltip_text = "天赋随人：招募那一刻定下，之后终身不变；高等级也只乘在成长之上。"


## 档位配色按组员的米色纸面重挑：原来的浅金/浅绿是给深色皮肤用的，
## 压在 ded0af 上几乎看不见。现在只用"深一档的同色系"表达强弱，靠明度差辨高低。
func _talent_color(value: float) -> Color:
	if value >= 1.12:
		return Color("9a5f27")
	if value > 1.005:
		return UI.GREEN
	if value < 0.995:
		return Color("9e4a38")
	return UI.MUTED


## 营地顶上的「材料栏」。工坊页并进旅团的兵装栏之后，这里是唯一能一眼看全
## 四条材料线 + 秘银的地方 —— 顶栏只有几个数字，不显示每条线的产出速度。
## 材料本来就是营地产出，挂在营地页最前面顺理成章，也不挤占旅团的立绘列。
func _build_forge_materials() -> void:
	forge_materials = pages.camp.materials


func _build_lobby() -> void:
	lobby_rows = pages.camp.visitors
	lobby_rows.add_theme_constant_override("separation", 12)
	lobby_header = pages.camp.swap
	lobby_header.pressed.connect(func(): action_requested.emit("lobby", ""))
	lobby_signature = ""


func _refresh_lobby() -> void:
	if lobby_rows == null or presentation.is_empty():
		return
	var rows: Array = presentation.get("lobby", [])
	if pages.camp.has_method("present_courtyard_visitors"):
		pages.camp.present_courtyard_visitors(rows)
	var cost := int(presentation.get("lobby_cost", Data.LOBBY_REFRESH_COST))
	var free := bool(presentation.get("lobby_free", false))
	var swap_state: Dictionary = presentation.get("lobby_refresh", {})
	if lobby_header != null:
		lobby_header.text = "换批 · 免费" if free else "换批 · %s" % _number(cost)
		UI.button_icon(lobby_header,"refresh",15)
		if pages.camp.has_method("_style_wood_plaque_button"):
			pages.camp._style_wood_plaque_button(lobby_header, false)
		else:
			UI.style_estate_button(lobby_header, 10.0, 4.0)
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
			talent.add_theme_color_override("font_color", UI.GREEN)
			talent.text += " · 已更新"
			if motion_feedback != null:motion_feedback.pulse(talent)
			var clear_highlight := Timer.new()
			clear_highlight.one_shot = true
			clear_highlight.wait_time = 2.5
			talent.add_child(clear_highlight)
			clear_highlight.timeout.connect(func():
				talent.text=original_text
				talent.add_theme_color_override("font_color", Color("665746"))
				clear_highlight.queue_free())
			clear_highlight.start()
	if pages.camp.active_drawer == "visitors" and pages.camp.recruit_drawer_open and not pages.camp.selected_candidate_id.is_empty():
		pages.camp.select_candidate(pages.camp.selected_candidate_id, false)


## 一张新人卡：左边是"这个人是谁 + 天赋三档"，右边是招募按钮。
## 天赋写成三档的名字（普通/良好/出众），不写小数点 —— 档位是离散的，
## 玩家要能一眼看出"这个人体质出众"，而不是去比 1.05 和 1.12。
func _lobby_card(entry: Dictionary, cost: int) -> Control:
	var hero: Dictionary = entry.get("hero", {})
	var candidate_id := str(entry.id)
	var card := HBoxContainer.new()
	card.set_meta("candidate_id", candidate_id)
	card.set_meta("selected", pages.camp.selected_candidate_id == candidate_id)
	card.custom_minimum_size = Vector2(0, 76)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_constant_override("separation", 10)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			pages.camp.select_candidate(candidate_id)
			if ui_audio != null:
				ui_audio.play("paper", -16.0))
	card.draw.connect(func():
		var r := Rect2(Vector2.ZERO, card.size.floor())
		if r.size.x > 12.0 and r.size.y > 12.0:
			var is_sel := bool(card.get_meta("selected", false))
			# Pure borderless recessed tatami washi seat with vermilion selection cushion!
			card.draw_rect(r, Color("efe4c9") if is_sel else Color("e4d9c2"))
			card.draw_rect(Rect2(0.0, 0.0, r.size.x, 2.0), Color(0.28, 0.20, 0.12, 0.11))
			card.draw_rect(Rect2(0.0, r.size.y - 1.0, r.size.x, 1.0), Color(1.0, 0.99, 0.94, 0.56))
			card.draw_rect(Rect2(0.0, 3.0, 4.0 if is_sel else 2.5, maxf(4.0, r.size.y - 6.0)), Color("9e4232") if is_sel else Color("a88e6b")))
	var spacer_l := Control.new()
	spacer_l.custom_minimum_size = Vector2(4, 0)
	spacer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(spacer_l)
	var visual := str(hero.get("visual_id",""))
	var inspect := Button.new()
	inspect.name = "Inspect"
	inspect.theme_type_variation = "QuietButton"
	inspect.custom_minimum_size = Vector2(56, 68)
	inspect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inspect.tooltip_text = "在居所中查看%s档案 · %s" % [hero.get("name",""),hero.get("job","")]
	inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	inspect.pressed.connect(_inspect_lobby_candidate.bind(candidate_id))
	card.add_child(inspect)
	var actor := preload("res://scripts/views/pixel_actor.gd").new()
	actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actor.ground_ratio = 0.92
	actor.preserve_relative_size = true
	actor.focus_idle_camera = true
	actor.max_display_size = Vector2(52.0, 62.0)
	actor.scale_step = 0.5
	actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inspect.add_child(actor)
	if character_library != null and not visual.is_empty():
		actor.set_visual(character_library, visual)
		actor.set_motion_enabled(not refs.has("motion") or not refs.motion.button_pressed)
	var text := VBoxContainer.new()
	text.name = "Identity"
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 2)
	card.add_child(text)
	var title := Label.new()
	var hero_name := String(hero.get("name", "?"))
	var hero_job := String(hero.get("job", ""))
	title.text = "%s · %s" % [hero_name, hero_job] if not hero_job.is_empty() and hero_job != hero_name else hero_name
	title.tooltip_text = "%s · %s" % [hero_job, hero.get("role", "")]
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.theme_type_variation = "SectionLabel"
	title.add_theme_color_override("font_color", Color("34291f"))
	text.add_child(title)
	var member_data: Dictionary = presentation.get("members", {}).get(str(entry.id), {})
	var mat_name := str(member_data.get("material_name", ""))
	if not mat_name.is_empty():
		var yield_line := Label.new()
		yield_line.text = "入团后产出：%s" % mat_name
		yield_line.theme_type_variation = "CaptionLabel"
		yield_line.add_theme_color_override("font_color", Color("8a5222"))
		text.add_child(yield_line)
	var tiers: Dictionary = entry.get("talent_tiers", {})
	var talent := Label.new()
	talent.name = "Talents"
	talent.text = "体质 %s · 力量 %s · 敏捷 %s" % [
		String(tiers.get("hp", "")), String(tiers.get("atk", "")), String(tiers.get("spd", ""))]
	talent.theme_type_variation = "CaptionLabel"
	talent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	talent.add_theme_color_override("font_color", Color("665746"))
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
	availability.add_theme_color_override("font_color", Color("b03f2c"))
	text.add_child(availability)
	var action := Button.new()
	action.name = "Recruit"
	action.set_meta("availability_label",availability)
	action.theme_type_variation = &"CaptionButton"
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.custom_minimum_size = Vector2(96, 32)
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.button_icon(action,"coin",16)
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
	if not action.disabled:
		UI.style_estate_seal_button(action, 10.0, 4.0)
	else:
		UI.style_estate_button(action, 10.0, 4.0)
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
	if refs.has("ambient_audio"):
		refs.ambient_audio.toggled.connect(func(enabled: bool):
			camp_dock.set_ambient_audio_enabled(enabled)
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
			camp_dock.calendar.origin = 0
			camp_dock.calendar.overrides.clear()
			camp_dock.calendar.festival_override = ""
			camp_dock.calendar.event_override = ""
			_set_climate(-1, -1)
		else:
			_save_settings())
	if pages.settings.has_signal("occasion_chosen"):
		pages.settings.occasion_chosen.connect(func(fest_id: String, ev_id: String):
			camp_dock.set_occasion_override(fest_id, ev_id)
			_save_settings())
	pages.settings.climate_reset_requested.connect(_reset_climate_auto)
	pages.settings.defaults_reset_requested.connect(_reset_default_preferences)
	pages.settings.fps_chosen.connect(func(target_fps: int):
		fps_cap = 30 if target_fps <= 30 else 60
		pages.settings.show_fps(fps_cap)
		_apply_fps_cap()
		_save_settings())
	if refs.has("dock_pinned"):
		refs.dock_pinned.toggled.connect(func(enabled: bool):
			window_mode.set_dock_pinned(enabled)
			_save_settings())
	if refs.has("volume_mute"):
		refs.volume_mute.pressed.connect(_toggle_master_mute)
	if refs.has("master_volume"):
		var vol_slider: HSlider = refs.master_volume
		vol_slider.drag_started.connect(func(): _dragging_volume = true)
		vol_slider.value_changed.connect(func(val: float):
			master_volume = clampi(roundi(val), 0, 100)
			if master_volume > 0:
				_last_nonzero_volume = master_volume
			_apply_master_volume()
			pages.settings.show_volume(master_volume)
			if not _dragging_volume:
				_save_settings()
				_play_volume_chime())
		vol_slider.drag_ended.connect(func(changed: bool):
			_dragging_volume = false
			if changed:
				_save_settings()
				_play_volume_chime())
	if refs.has("ui_sfx"):
		refs.ui_sfx.toggled.connect(func(enabled: bool):
			ui_sfx_enabled = enabled
			if ui_audio != null and ui_audio.has_method("set_enabled"):
				ui_audio.set_enabled(enabled)
			_save_settings())
	camp_dock.refresh_environment()
	pages.settings.bind_feedback(ui_audio, motion_feedback)
	pages.settings.show_volume(master_volume)
	pages.settings.show_fps(fps_cap)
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


func _reset_climate_auto() -> void:
	camp_dock.calendar.overrides.clear()
	camp_dock.calendar.festival_override = ""
	camp_dock.calendar.event_override = ""
	_set_climate(-1, -1)
	show_message("天象校准参数已全部恢复自动。")


func _apply_fps_cap() -> void:
	var target := fps_cap if (management_window != null and management_window.visible) else mini(30, fps_cap)
	Engine.max_fps = clampi(target, 30, 60)


func _apply_master_volume() -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, master_volume <= 0)
	AudioServer.set_bus_volume_db(bus, -80.0 if master_volume <= 0 else linear_to_db(float(master_volume) / 100.0))


func _play_volume_chime() -> void:
	if master_volume <= 0 or ui_audio == null or not ui_audio.has_method("play_preview"):
		return
	var now := Time.get_ticks_msec()
	if now - _last_chime_ms < 180:
		return
	_last_chime_ms = now
	ui_audio.play_preview()


func _toggle_master_mute() -> void:
	if master_volume > 0:
		_last_nonzero_volume = master_volume
		master_volume = 0
	else:
		master_volume = clampi(_last_nonzero_volume, 10, 100)
	if refs.has("master_volume"):
		refs.master_volume.set_value_no_signal(float(master_volume))
	_apply_master_volume()
	pages.settings.show_volume(master_volume)
	_save_settings()
	if master_volume > 0:
		_play_volume_chime()


func _reset_default_preferences() -> void:
	fps_cap = 60
	master_volume = 100
	_last_nonzero_volume = 100
	ui_sfx_enabled = true
	if refs.has("ui_scale"):
		refs.ui_scale.select(0)
	if refs.has("dock_pinned"):
		refs.dock_pinned.set_pressed_no_signal(true)
	refs.pinned.set_pressed_no_signal(false)
	refs.motion.set_pressed_no_signal(false)
	if refs.has("master_volume"):
		refs.master_volume.set_value_no_signal(100.0)
	if refs.has("ui_sfx"):
		refs.ui_sfx.set_pressed_no_signal(true)
	if refs.has("ambient_audio"):
		refs.ambient_audio.set_pressed_no_signal(true)
	refs.thunder.set_pressed_no_signal(true)
	pages.settings._sync_switches()
	pages.settings.show_volume(100)
	pages.settings.show_fps(60)
	window_mode.set_scale(0.0)
	window_mode.set_dock_pinned(true)
	window_mode.set_pinned(management_window, false)
	camp_dock.set_thunder_enabled(true)
	camp_dock.set_ambient_audio_enabled(true)
	if ui_audio != null and ui_audio.has_method("set_enabled"):
		ui_audio.set_enabled(true)
	_apply_master_volume()
	_apply_fps_cap()
	_sync_portrait_playback()
	pages.settings.sync_display_preview(1.0, false, false, true)
	window_mode.reset_layout()
	_save_settings()
	show_message("已恢复默认显示、帧率与声响偏好，旅团存档未受影响。")

func _record_climate_chronicle() -> void:
	if camp_dock == null or camp_dock.conditions.is_empty():
		return
	var ph_list: Array = climate_chronicle.get("phenomena", [])
	var term_list: Array = climate_chronicle.get("terms", [])
	var occ_list: Array = climate_chronicle.get("occasions", [])
	var active_ids: Array = camp_dock.phenomena.get("active_ids", [])
	for pid in active_ids:
		var s_pid := String(pid)
		if not s_pid.is_empty() and not ph_list.has(s_pid):
			ph_list.append(s_pid)
	var term_name := String(camp_dock.conditions.get("solar_term_name", ""))
	if not term_name.is_empty() and not term_list.has(term_name):
		term_list.append(term_name)
	var occ_id := String(camp_dock.conditions.get("occasion_id", ""))
	if not occ_id.is_empty() and not occ_list.has(occ_id):
		occ_list.append(occ_id)
	climate_chronicle["phenomena"] = ph_list
	climate_chronicle["terms"] = term_list
	climate_chronicle["occasions"] = occ_list
	if codex_page != null and codex_page.has_method("set_climate_chronicle"):
		codex_page.set_climate_chronicle(climate_chronicle)


func _sync_camp_page_environment() -> void:
	var moon_phase := float(camp_dock.conditions.get("moon_phase", 0.5))
	_record_climate_chronicle()
	if pages.has("camp") and pages.camp.has_method("set_environment"):
		var intra_d: Dictionary = camp_dock.phenomena.get("intraday", {})
		var eff_frost := maxf(camp_dock.weather.frost, float(intra_d.get("frost_now", 0.0)) * 0.65)
		pages.camp.set_environment(
			camp_dock.daylight,
			int(camp_dock.conditions.get("season", 0)),
			camp_dock.weather.sky.z,
			camp_dock.wind,
			camp_dock.current_minute,
			int(camp_dock.conditions.get("weather", 0)),
			camp_dock.weather.rates.x,
			camp_dock.weather.rates.y,
			camp_dock.weather.snow_depth.y,
			camp_dock.weather.wetness,
			camp_dock.weather.storm,
			moon_phase,
			camp_dock.phenomena_vec,
			camp_dock.celestial_vec,
			eff_frost
		)
		if pages.camp.has_method("set_occasion"):
			pages.camp.set_occasion(camp_dock.active_festival_id, camp_dock.active_event_id, camp_dock.active_term_decor)
	if is_instance_valid(floating_status) and floating_status.has_method("set_environment"):
		floating_status.set_environment(
			camp_dock.daylight,
			int(camp_dock.conditions.get("season", 0)),
			int(camp_dock.conditions.get("weather", 0)),
			camp_dock.weather.snow_depth.y,
			int(presentation.get("camp", {}).get("level", camp_dock.headquarters_level))
		)

func _display_conditions(state: Dictionary) -> void:
	pages.settings.show_conditions(state, camp_dock.calendar.season_override, camp_dock.calendar.weather_override)
	if pages.settings.has_method("show_occasion"):
		pages.settings.show_occasion(camp_dock.calendar.festival_override, camp_dock.calendar.event_override)
	_sync_camp_page_environment()
	if pages.has("roster") and pages.roster.has_method("set_environment"):
		pages.roster.set_environment(camp_dock.daylight, int(camp_dock.conditions.get("season", 0)), int(presentation.get("camp", {}).get("level", 1)), float(camp_dock.conditions.get("moon_phase", 0.5)))
	if achievement_page != null and achievement_page.has_method("set_environment"):
		achievement_page.set_environment(camp_dock.daylight)
	if codex_page != null and codex_page.has_method("set_environment"):
		codex_page.set_environment(camp_dock.daylight)

func _display_camp_time(minute: int) -> void:
	refs.camp_time.set_value_no_signal(minute)
	refs.camp_time_label.text = "%02d:%02d" % [minute / 60, minute % 60]
	pages.settings.show_time(refs.camp_time_label.text, camp_dock.temperature)
	pages.settings.show_atmosphere(camp_dock.calendar.overrides, camp_dock.wind, camp_dock.weather.target_rates, camp_dock.temperature)
	_sync_camp_page_environment()
	if pages.has("roster") and pages.roster.has_method("set_environment"):
		pages.roster.set_environment(camp_dock.daylight, int(camp_dock.conditions.get("season", 0)), int(presentation.get("camp", {}).get("level", 1)), float(camp_dock.conditions.get("moon_phase", 0.5)))
	if achievement_page != null and achievement_page.has_method("set_environment"):
		achievement_page.set_environment(camp_dock.daylight)
	if codex_page != null and codex_page.has_method("set_environment"):
		codex_page.set_environment(camp_dock.daylight)
	if active_page == "almanac" and management_window.visible:
		_refresh_almanac()

func _refresh_almanac() -> void:
	if presentation.has("created_at"):
		pages.almanac.present(camp_dock, refs.camp_time_label.text, presentation.created_at,
			String(presentation.get("first_play_date", "")), presentation.get("daily_logs", {}),
			int(presentation.get("journey_day", 0)), climate_chronicle)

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
	if enabled:
		var brass_normal := UI.padded_ornament("ead092", "946b32", 12.0, 5.0, "button", true)
		var brass_hover := UI.padded_ornament("f2dba4", "946b32", 12.0, 5.0, "button", true)
		economy_button.add_theme_stylebox_override("normal", brass_normal)
		economy_button.add_theme_stylebox_override("hover", brass_hover)
		economy_button.add_theme_stylebox_override("pressed", brass_normal)
		economy_button.add_theme_stylebox_override("hover_pressed", brass_hover)
		for col in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			economy_button.add_theme_color_override(col, UI.INK)
	else:
		UI.style_tablet_button(economy_button, 12.0, 5.0)
	if economy_repair_button != null:
		# 没有脏痕迹时按钮就是灰的：让"要不要点"变成看得见的事实，而不是点了才知道。
		economy_repair_button.disabled = enabled or not bool(data.get("pollution", false))
	var body := String(data.get("summary", "经济测试未开启"))
	if body.ends_with("。"):
		body = body.left(body.length() - 1)
	var path := String(data.get("path", ""))
	if not path.is_empty():
		body += "\n" + path
	economy_summary.text = body
	if pages.has("settings") and pages.settings.has_method("sync_economy_preview"):
		pages.settings.sync_economy_preview(enabled, bool(data.get("pollution", false)))


func _build_achievement_panel() -> void:
	achievement_page = AchievementPage.new()
	achievement_page.name = "AchievementPage"
	achievement_page.theme = refs.management.theme
	achievement_page.visible = false
	pages.settings.get_parent().add_child(achievement_page)
	pages["achievements"] = achievement_page
	achievement_entry = nav.achievements
	achievement_dot = achievement_entry.get_node("Plaque/Content/Caption/PendingReward")
	achievement_page.sound_requested.connect(func(kind: String):
		if ui_audio == null:
			return
		var vol := -25.0 if kind == "ema_hover" else (-22.0 if kind == "focus_tick" else (-18.0 if kind == "ema_blind_tap" else (-13.0 if kind in ["claim_celebrate", "claim_secret", "milestone_chime"] else -17.0)))
		ui_audio.play(kind, vol))
	achievement_page.claim_requested.connect(func(id: String):
		action_requested.emit("claim_achievement", id))

func _refresh_achievements() -> void:
	var data: Dictionary = presentation.get("achievements", {})
	achievement_page.render(data)
	var pending := int(data.get("pending_count", 0))
	achievement_dot.visible = pending > 0
	var hint := " · %d 项奖励待领取" % pending if pending > 0 else ""
	achievement_entry.tooltip_text = "功绩阁 · 已解锁 %d / %d%s · 快捷键 6" % [int(data.get("unlocked", 0)), int(data.get("total", 0)), hint]

func _build_codex_panel() -> void:
	codex_page = CodexPage.new()
	codex_page.name = "CodexPage"
	codex_page.theme = refs.management.theme
	codex_page.visible = false
	pages.settings.get_parent().add_child(codex_page)
	pages["codex"] = codex_page
	codex_entry = nav.codex
	codex_dot = codex_entry.get_node("PendingDot")
	codex_page.entry_read_requested.connect(func(volume: String, visual_id: String): action_requested.emit("codex_read", "%s@%s" % [volume, visual_id]))
	codex_page.roster_inspect_requested.connect(func(member_id: String):
		refs.search.text = ""
		_filter_roster(0)
		_select_hero(member_id)
		_navigate("roster"))
	codex_page.return_requested.connect(func(page_key: String):
		if pages.has(page_key):
			_navigate(page_key))
	if codex_page.has_signal("neighbor_visit_requested"):
		codex_page.neighbor_visit_requested.connect(_open_neighbor_from_dock)
	codex_page.sound_requested.connect(func(kind: String):
		if ui_audio == null:
			return
		var vol := -15.0 if kind == "seal" else (-18.0 if kind == "paper" else -16.0)
		ui_audio.play(kind, vol))
	if pages.has("almanac") and pages.almanac.has_signal("codex_chronicle_requested"):
		pages.almanac.codex_chronicle_requested.connect(func(sub_filter: String):
			open_codex_almanac(sub_filter, "almanac"))

func _build_roster_lore_link() -> void:
	if refs.roster_browser == null:
		return
	roster_lore_button = Button.new()
	roster_lore_button.name = "OpenHumanCodex"
	roster_lore_button.tooltip_text = "异闻传记 · 前往图鉴查看完整传记与演武"
	roster_lore_button.pressed.connect(func():
		if not selected_visual.is_empty():
			open_codex_entry("humans", selected_visual, "roster"))
	if refs.roster_browser.has_method("mount_header_lore_button"):
		refs.roster_browser.mount_header_lore_button(roster_lore_button)
	else:
		refs.roster_browser.journal_view.content.add_child(roster_lore_button)

func open_codex_entry(volume: String, visual_id: String, return_page := "") -> void:
	if modal != null and modal.visible:
		return
	_navigate("codex")
	if codex_page != null:
		codex_page.open_entry(volume, visual_id, false, return_page)

func open_codex_almanac(sub_filter := "", return_page := "") -> void:
	if modal != null and modal.visible:
		return
	_navigate("codex")
	if codex_page != null:
		if codex_page.has_method("set_climate_chronicle"):
			codex_page.set_climate_chronicle(climate_chronicle)
		if codex_page.has_method("open_almanac_chronicle"):
			codex_page.open_almanac_chronicle(sub_filter, return_page)

func _refresh_codex() -> void:
	if codex_page == null:
		return
	if codex_page.has_method("set_climate_chronicle"):
		codex_page.set_climate_chronicle(climate_chronicle)
	codex_page.render(presentation)
	var data: Dictionary = presentation.get("codex", {})
	var unread := int(data.get("unread_count", 0))
	codex_dot.visible = unread > 0
	var tail := " · %d 条新收录" % unread if unread > 0 else ""
	codex_entry.tooltip_text = "异闻图鉴 · 魔物 %d/%d · 人物 %d/%d%s · 快捷键 8" % [
		int(data.get("monsters_defeated", 0)), int(data.get("monsters_total", 14)),
		int(data.get("humans_recruited", 0)), int(data.get("humans_total", 6)), tail]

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
	var was_open := management_window.visible
	_roster_drawer_pinned = false
	if refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(false, false)
	management_window.hide()
	_apply_fps_cap()
	refs.home.set_pressed_no_signal(true)
	for button in nav.values():
		button.set_pressed_no_signal(false)
	if camp_dock != null and camp_dock.has_method("set_active_page"):
		camp_dock.set_active_page("")
	if was_open and ui_audio != null:
		ui_audio.play("paper", -19.0)
	camp_dock.queue_redraw()
	_focus_dock()

func _drag_management_window(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		window_mode.drag(management_window)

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
	var floating_shadow := get_node_or_null("FloatingShadow")
	if floating_shadow != null:
		floating_shadow.visible = floating_status.visible
	var blocker: Control = refs.get("dock_blocker")
	if is_instance_valid(blocker):
		if floating_status.visible:
			var pad := window_mode.Layout.FLOATING_SHADOW
			blocker.offset_left = float(pad.x)
			blocker.offset_top = float(pad.y)
			blocker.offset_right = -float(pad.z)
			blocker.offset_bottom = -float(pad.w)
		else:
			blocker.offset_left = 0.0
			blocker.offset_top = 0.0
			blocker.offset_right = 0.0
			blocker.offset_bottom = 0.0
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

func _rect_window_polygon(window: Window, logical_rect: Rect2) -> PackedVector2Array:
	var viewport_size := Vector2(window.size)
	var canvas_size := Vector2(window.content_scale_size)
	if canvas_size.x <= 0.0 or canvas_size.y <= 0.0 or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return PackedVector2Array()
	var scale := minf(viewport_size.x / canvas_size.x, viewport_size.y / canvas_size.y)
	var origin := (viewport_size - canvas_size * scale) / 2.0
	var p0 := origin + logical_rect.position * scale
	var p1 := origin + logical_rect.end * scale
	return PackedVector2Array([Vector2(p0.x, p0.y), Vector2(p1.x, p0.y), Vector2(p1.x, p1.y), Vector2(p0.x, p1.y)])

func _sync_window_shape() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(management_window) and management_window.visible:
		var mpad := window_mode.Layout.MANAGEMENT_SHADOW
		var mrect := Rect2(Vector2(mpad.x, mpad.y), Vector2(window_mode.Layout.MANAGEMENT_SIZE))
		management_window.mouse_passthrough_polygon = _rect_window_polygon(management_window, mrect)
	if window_mode.concealed:
		get_window().mouse_passthrough_polygon = PackedVector2Array()
		return
	if window_mode.compact:
		var fpad := window_mode.Layout.FLOATING_SHADOW
		var frect := Rect2(Vector2(fpad.x, fpad.y), Vector2(window_mode.Layout.FLOATING_SIZE))
		get_window().mouse_passthrough_polygon = _rect_window_polygon(get_window(), frect)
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
		if is_instance_valid(camp_dock):
			camp_dock.grab_focus()

func _update_floating() -> void:
	var camp: Dictionary = presentation.camp
	if is_instance_valid(camp_dock) and floating_status.has_method("set_environment"):
		floating_status.set_environment(
			camp_dock.daylight,
			int(camp_dock.conditions.get("season", 0)),
			int(camp_dock.conditions.get("weather", 0)),
			camp_dock.weather.snow_depth.y,
			int(camp.get("level", 1))
		)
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

func _open_expedition_party() -> void:
	if modal.visible:
		return
	_navigate("expedition")
	if is_instance_valid(expedition) and not expedition.battle_running and not expedition.team_button.disabled and not expedition.formation.visible:
		expedition._toggle_formation()


func _select_roster_team(team: int) -> void:
	roster_team = clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	_refresh_roster()


func _open_party_management(team: int = 0, member_id: String = "") -> void:
	if modal.visible:return
	roster_team = team
	pages.roster.show_monsters(false)
	_filter_roster(1)
	_navigate("roster")
	var target := member_id
	if target.is_empty():
		var party: Array = presentation.get("party", [])
		if not party.is_empty():
			target = str(party[0])
	if not target.is_empty():
		_select_deployed(target)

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

func _sync_expedition_frame() -> void:
	if active_page == "expedition":
		_apply_page_chrome("expedition", expedition.battle_running)

func _toggle_navigate(key: String) -> void:
	if key == "forge" or not pages.has(key) or modal.visible:
		return
	if management_window.visible and active_page == key:
		if key == "camp" and not pages.camp.active_drawer.is_empty():
			pages.camp.open_drawer("")
			return
		if key == "roster" and refs.has("roster_browser") and refs.roster_browser.drawer_open:
			refs.roster_browser.set_drawer_open(false, true)
			return
		if key == "codex" and codex_page != null and codex_page.is_detail_open():
			codex_page.close_detail(true)
			return
		_return_to_camp()
		return
	_navigate(key)

func _open_storehouse_from_dock() -> void:
	if modal.visible:
		return
	var already_in_store: bool = management_window.visible and active_page == "camp" and pages.has("camp") and (str(pages.camp.active_drawer) == "store" or str(pages.camp.get("_pending_room")) == "store")
	if already_in_store:
		_return_to_camp()
		return
	if (not management_window.visible or active_page != "camp") and pages.has("camp") and pages.camp.has_method("open_drawer"):
		pages.camp.open_drawer("store")
		_navigate("camp")
	else:
		_navigate("camp")
		if pages.has("camp") and pages.camp.has_method("open_drawer"):
			pages.camp.open_drawer("store")

func _snap_dock_to_bottom() -> void:
	if modal != null and modal.visible:
		return
	if not window_mode.dock_anchored:
		window_mode.snap_dock_to_bottom()
		if ui_audio != null:
			ui_audio.play("wood", -18.0)

func _open_neighbor_from_dock(npc_id: String) -> void:
	if modal != null and modal.visible:
		return
	var env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers) else {}
	if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers):
		var CampNpcs := preload("res://scripts/models/camp_npcs.gd")
		var greet := CampNpcs.contextual_line(npc_id, env, "talk", 0)
		camp_dock.villagers.show_speech_bubble(npc_id, greet, false)
	if pages.camp.neighbors_panel != null:
		pages.camp.neighbors_panel.set_environment(camp_dock.daylight, env)
	if not management_window.visible or active_page != "camp":
		pages.camp.open_neighbor(npc_id)
		_navigate("camp")
	else:
		_navigate("camp")
		pages.camp.open_neighbor(npc_id)

func show_npc_interaction_result(result: Dictionary) -> void:
	var env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers) else {}
	if pages.has("camp") and pages.camp.neighbors_panel != null:
		pages.camp.neighbors_panel.set_environment(camp_dock.daylight, env)
		pages.camp.apply_npc_feedback(result)
	if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers):
		var npc_id := String(result.get("npc_id", ""))
		var verb := String(result.get("verb", "talk"))
		var CampNpcs := preload("res://scripts/models/camp_npcs.gd")
		var line := CampNpcs.contextual_line(npc_id, env, verb, int(result.get("story_index", 0)))
		camp_dock.villagers.show_speech_bubble(npc_id, line, verb == "gift" or bool(result.get("leveled_up", false)))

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
	if key == "expedition":
		_expedition_settled = false
	_sync_dock_expedition()
	nav.forge.set_pressed_no_signal(false)
	management_window.title = "远征旅团 · " + PAGE_NAMES.get(key, "管理")
	_apply_page_chrome(key, key == "expedition" and expedition.battle_running)
	window_mode.set_management_layout("map" if key == "expedition" else "panel")
	refs.home.set_pressed_no_signal(key not in ["expedition", "codex"])
	for id in pages:
		pages[id].visible = id == key
		nav[id].set_pressed_no_signal(id == key)
	if camp_dock != null and camp_dock.has_method("set_active_page"):
		camp_dock.set_active_page(key)
	if key == "roster" and page_changed and not _roster_drawer_pinned and refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(false, false)
	_refresh()
	if key == "almanac" and page_changed:
		pages.almanac.show_today()
	_adapt_layout()
	window_mode.open_management(get_window(), management_window)
	_apply_fps_cap()
	if page_changed:
		if ui_audio != null:
			ui_audio.play("paper", -17.0)
		if motion_feedback != null:
			motion_feedback.reveal(pages[key])
	refs.management_surface.grab_focus()
	if key == "codex" and codex_page != null:
		if codex_page.has_method("set_environment") and camp_dock != null:
			codex_page.set_environment(camp_dock.daylight)
		if not page_changed and codex_page.is_detail_open():
			codex_page.close_detail(true)
		else:
			codex_page.clear_return_origin()
	if key == "achievements" and page_changed:
		if achievement_page.has_method("set_environment") and camp_dock != null:
			achievement_page.set_environment(camp_dock.daylight)
		achievement_page.show_pending_reward()
	if key == "expedition" and expedition.battle_layer.settle_panel.is_visible_in_tree() and not expedition.battle_layer.settle_map_button.disabled:
		expedition.battle_layer.settle_map_button.grab_focus()

func _on_hall_character_clicked(visual_id: String) -> void:
	if visual_id == selected_visual and refs.has("roster_browser") and refs.roster_browser.has_method("is_drawer_open") and refs.roster_browser.is_drawer_open():
		_roster_drawer_pinned = false
		refs.roster_browser.set_drawer_open(false, true)
		if ui_audio != null:
			ui_audio.play("paper", -18.0)
		return
	if ui_audio != null:
		ui_audio.play("wood", -16.0)
	_select_visual(visual_id, true)


func _on_hall_empty_clicked() -> void:
	if refs.has("roster_browser") and refs.roster_browser.is_drawer_open():
		_roster_drawer_pinned = false
		refs.roster_browser.set_drawer_open(false, true)
		if ui_audio != null:
			ui_audio.play("paper", -18.0)


func _select_hero(id: String, animate_drawer := false) -> void:
	selected_hero = id
	for visual_id in visual_members:
		if visual_members[visual_id] == id:
			selected_visual = visual_id
	_roster_drawer_pinned = true
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.selected_visual = selected_visual
	if refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(true, animate_drawer)
	_refresh()
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.focus_visual(selected_visual, animate_drawer)


func _select_visual(id: String, animate_drawer := false) -> void:
	selected_visual = id
	if visual_members.has(id):
		selected_hero = str(visual_members[id])
	_roster_drawer_pinned = true
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.selected_visual = selected_visual
	if refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(true, animate_drawer)
	_refresh()
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.focus_visual(selected_visual, animate_drawer)

func _refresh() -> void:
	if presentation.is_empty() or not refs.has("gold"):
		return
	if presentation.has("game_seconds"):
		camp_dock.set_game_clock(float(presentation.get("game_seconds", 400.0)))
	camp_dock.queue_redraw()
	camp_dock.present_resources(presentation)
	_sync_dock_progress()
	_update_floating()
	_refresh_roster()
	_refresh_details()
	_refresh_talent()
	_refresh_lobby()
	_refresh_forge_materials()
	_refresh_equipment()
	_refresh_economy_panel()
	_bind_availability(refs.camp_upgrade, refs.camp_reason, presentation.camp.action)
	if is_instance_valid(camp_dock) and camp_dock.has_method("set_camp_upgrade_ready"):
		camp_dock.set_camp_upgrade_ready(bool(presentation.camp.action.get("available", false)))
	if pages.camp.has_method("set_offline_reward"):
		pages.camp.set_offline_reward(offline_reward)
	pages.camp.present(presentation)
	pages.camp.update_progress(camp_progress)
	_sync_camp_page_environment()
	camp_dock.set_headquarters_level(int(presentation.camp.level))
	if active_page == "almanac":
		_refresh_almanac()
	# 成就改成主分支独立的一页（功绩阁），这里只负责把页面数据刷新一遍。
	_refresh_achievements()
	_refresh_codex()
	if restore_button != null:
		restore_button.disabled = not restore_available
		restore_hint.text = _format_backup_hint()
	_refresh_archive_meta()
	expedition.set_maintenance(not bool(presentation.get("expedition_enabled", true)))
	expedition.present_party(presentation)
	expedition.present_codex(presentation.get("codex", {}))
	if pages.has("pvp") and pages.pvp.has_method("present"):
		pages.pvp.present(presentation)
	var names: Array[String] = []
	for id in presentation.party:
		var hero: Dictionary = presentation.members[id].hero
		names.append(str(hero.name))
	if names.is_empty():
		refs.pvp_party.text = "出战 0 / %d · 尚未安排出战成员，可前往远征编队" % presentation.party_limit
	else:
		refs.pvp_party.text = "出战 %d / %d · %s" % [presentation.party.size(), presentation.party_limit, " / ".join(names)]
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
	# Order cards consistently: owned -> recruitable/locked -> unimplemented.
	var buckets := [[], [], []]
	for visual_id in roster_cards:
		var member_id := str(visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var tier := 0 if owned else (1 if not member_id.is_empty() else 2)
		buckets[tier].append(roster_cards[visual_id])
	var slot_index := 0
	for bucket in buckets:
		for card in bucket:
			if card.get_index() != slot_index:
				refs.roster_grid.move_child(card, slot_index)
			slot_index += 1
	refs.roster_browser.set_has_results(count > 0)
	refs.selection_empty.visible = count == 0
	refs.roster_empty.visible = false
	refs.roster_empty.text = "没有符合条件的成员。"
	refs.roster_count.text = "%d 人" % count
	refs.roster_count.tooltip_text = "当前筛选显示 %d 人 · 图录共 %d 种外观" % [count,roster_cards.size()]
	refs.roster_count.mouse_filter = Control.MOUSE_FILTER_PASS
	refs.roster_browser.update_page_number(selected_visual)
	# Partition characters for the Residence Hall:
	# Lower floors ALWAYS prioritize recruited/owned heroes; upper floors display all remaining heroes (10 per floor).
	var hall_owned: Array = []
	var hall_other: Array = []
	for visual_id in roster_cards:
		var member_id := str(visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var title: String = character_library.title(visual_id)
		var group: String = character_library.group_title(visual_id)
		var state := _card_state(member_id, data, owned)
		var haystack: String = title + group + str(visual_id)
		if not member_id.is_empty():
			var hs: Dictionary = data.get("hero", {})
			haystack += String(hs.get("name", "")) + String(hs.get("job", ""))
		if not query.is_empty() and not haystack.to_lower().contains(query):
			continue
		var entry := {
			"visual_id": str(visual_id),
			"member_id": member_id,
			"name": String(data.get("hero", {}).get("name", title)) if not member_id.is_empty() else title,
			"owned": owned,
			"level": int(data.get("member", {}).get("level", 1)) if owned else 1,
			"state": state,
			"status": _card_status(state, data),
			"sort_rank": 0 if owned else (1 if state.is_empty() else (2 if state == "locked" else 3)),
		}
		if owned:
			hall_owned.append(entry)
		else:
			hall_other.append(entry)
	hall_owned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.sort_rank) < int(b.sort_rank))
	hall_other.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.sort_rank) < int(b.sort_rank))
	if pages.has("roster") and pages.roster.has_method("present_hall"):
		pages.roster.present_hall(character_library, hall_owned, hall_other, selected_visual)
		pages.roster.set_environment(camp_dock.daylight, int(camp_dock.conditions.get("season", 0)), int(presentation.get("camp", {}).get("level", 1)), float(camp_dock.conditions.get("moon_phase", 0.5)))
	refs.roster_browser.adapt_layout()


## 筛选或搜索变了之后，如果选中的卡已经被筛掉，就跳到第一张还看得见的卡。
## 这段原来写在 _refresh_roster 里，而 _refresh_roster 每次数值刷新都会跑（工坊点卡
## 也会触发），于是"在名录里选了个已编队成员、再进工坊点别的卡"就会被悄悄打回
## 名录第一张——表现就是工坊里点角色没反应。所以它只能挂在筛选条件变更上。
func _keep_selection_visible() -> void:
	var first_visible := ""
	for child in refs.roster_grid.get_children():
		if not child.visible:
			continue
		for visual_id in roster_cards:
			if roster_cards[visual_id] == child:
				first_visible = str(visual_id)
				break
		if not first_visible.is_empty():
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
		if roster_lore_button != null:
			roster_lore_button.hide()
		refs.upgrade.icon = null
		refs.hero_name.text = character_library.title(selected_visual)
		refs.hero_role.text = character_library.group_title(selected_visual) + "\n外观预览"
		refs.roster_browser.level_badge.hide()
		for value in refs.stat_values.values():
			value.text = "—"
		var unimpl_skill_hdr: Label = refs.roster_browser.journal_view.content.get_node_or_null("SkillHeading")
		if unimpl_skill_hdr != null:
			unimpl_skill_hdr.text = "战技"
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
	if roster_lore_button != null:
		roster_lore_button.visible = codex_page != null and codex_page.volume_order.get("humans", []).has(selected_visual)
	var data: Dictionary = presentation.members[selected_hero]
	var hero: Dictionary = data.hero
	var member: Dictionary = data.member
	var owned: bool = data.owned
	refs.upgrade.icon = null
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
	var skill_hdr: Label = refs.roster_browser.journal_view.content.get_node_or_null("SkillHeading")
	if skill_hdr != null and not str(hero.skill).is_empty():
		skill_hdr.text = "战技 · %s" % str(hero.skill)
		refs.hero_skill.set_description(str(hero.detail))
	else:
		refs.hero_skill.set_description("%s\n%s" % [hero.skill, hero.detail])
	# 职业锁：解锁条件是派生量，界面每次刷新都从快照里读"怎么解锁 / 现在到哪了"。
	if not owned and not bool(data.get("unlocked", true)):
		refs.member_status.text = "未解锁"
		refs.hero_portrait.modulate = LOCKED_TINT
		refs.upgrade.text = "未解锁"
		refs.upgrade.icon = null
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = String(data.unlock_text)
		refs.upgrade_preview.text = ""
		refs.hero_reason.text = "%s · %s" % [String(data.unlock_text), String(data.unlock_hint)]
		return
	var action := "upgrade" if owned else "recruit"
	var available: Dictionary = data.actions[action]
	refs.upgrade.text = "升至 %d 级" % (int(member.level)+1) if owned else "招募"
	if owned and data.level_at_limit:
		# 撞的是营火硬墙还是绝对上限，按钮上就要说清楚——不然玩家会以为角色练到头了。
		var wall := int(data.get("level_cap", 40))
		var ceiling := int(presentation.get("level_cap_max", 40))
		refs.upgrade.text = "已满级" if wall >= ceiling else "已达上限" if bool(presentation.get("camp_at_maximum",false)) else "需扩建本阵"
	refs.upgrade_preview.text = "金币 %s" % _number(int(available.cost)) if not (owned and data.level_at_limit) else ""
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
		refs.roster_browser.present_growth(data, int(presentation.get("gold", 0)), bool(presentation.get("camp_at_maximum", false)))
		return
	refs.gear_title.text = "兵装 · +%d" % int(data.member.gear)
	var offer: Dictionary = data.actions.forge
	if not data.gear_at_limit:
		refs.forge_preview.text = "金币 %s · %s %s" % [
			_number(int(offer.gold_cost)), str(data.material_name), _number(int(offer.cost))]
	else:
		refs.forge_preview.text = ""
	refs.forge.text = "强化至 +%d" % (int(data.member.gear)+1) if not data.gear_at_limit else "兵装已满级"
	_bind_availability(refs.forge, refs.forge_reason, offer)
	refs.forge_reason.visible = not data.gear_at_limit and not refs.forge_reason.text.is_empty()
	refs.forge_preview.set_value(refs.forge_preview.text)
	refs.forge_reason.set_value(refs.forge_reason.text)
	refs.roster_browser.present_growth(data, int(presentation.get("gold", 0)), bool(presentation.get("camp_at_maximum", false)))

func _forge_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	if ui_audio != null:
		ui_audio.play("seal", -14.0)
	if refs.has("roster_browser") and refs.roster_browser.portrait_view.has_method("celebrate_action"):
		refs.roster_browser.portrait_view.celebrate_action()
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
	if ui_audio != null:
		ui_audio.play("chime", -14.0)
	if refs.has("roster_browser") and refs.roster_browser.portrait_view.has_method("celebrate_action"):
		refs.roster_browser.portrait_view.celebrate_action()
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
func show_modal(title: String, body: String, accept := "知道了", callback := Callable(), cancel := false, receipt := false) -> void:
	refs.offline_receipt.visible = receipt
	refs.modal_body.visible = not receipt
	UI.Typography.apply(refs.modal_title, &"heading" if receipt else &"display")
	if receipt:
		if is_instance_valid(camp_dock) and refs.offline_receipt.has_method("set_camp_context"):
			var c_lv := int(presentation.get("camp", {}).get("level", maxi(1, camp_dock.headquarters_level)))
			refs.offline_receipt.set_camp_context(
				camp_dock.daylight,
				int(camp_dock.conditions.get("season", 0)),
				c_lv,
				float(camp_dock.weather.snow_depth.y),
				int(camp_dock.conditions.get("weather", 0))
			)
		if refs.offline_receipt.has_method("set_party_context") and character_library != null:
			var party_visuals: Array[String] = []
			var members_dict: Dictionary = presentation.get("members", {})
			for pid in presentation.get("party", []):
				var m_entry: Dictionary = members_dict.get(str(pid), {})
				var vid := str(m_entry.get("hero", {}).get("visual_id", ""))
				if not vid.is_empty() and character_library.entries.has(vid) and not party_visuals.has(vid):
					party_visuals.append(vid)
				if party_visuals.size() >= 3:
					break
			if party_visuals.size() < 2:
				for m_entry in members_dict.values():
					if m_entry is Dictionary and bool(m_entry.get("owned", false)):
						var vid := str(m_entry.get("hero", {}).get("visual_id", ""))
						if not vid.is_empty() and character_library.entries.has(vid) and not party_visuals.has(vid):
							party_visuals.append(vid)
						if party_visuals.size() >= 3:
							break
			refs.offline_receipt.set_party_context(character_library, party_visuals, maxi(1, int(presentation.get("journey_day", 1))))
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
	if modal.has_method("configure_presentation"):
		modal.configure_presentation(title, body, receipt, cancel)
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
	show_modal("旅团菜单", "窗口、音效与存档设置请前往设置页。", "前往设置", open_settings, true)
	refs.modal_cancel.text = "继续游戏"

func _show_help() -> void:
	show_modal("旅团操作指南",
		"【远征与双队并行】\n"
		+ "在舆图底部切换一队/二队、选关并点「编队」排阵出征；两队可并行作战且互不占关，顶部标签随时在地图与各队战场间切换，结算 5 秒后自动继续。\n\n"
		+ "【居所与修习】\n"
		+ "多楼层町家查看旅团成员档案、升级、突破/觉醒与强化兵装（旅团名额随营火最高扩至 10–12 人）。\n\n"
		+ "【本阵与招贤】\n"
		+ "庭院通往土藏库房、本阵主殿与招贤茶寮；茶寮「换批」重掷姓名与天赋，入帐即定型。\n\n"
		+ "【资源与上限】\n"
		+ "金币、木材、铁锭用于招募、强化与扩建；秘银由星台每 12 小时凝 1 枚（上限 3 枚），用于突破与觉醒。\n"
		+ "成员等级上限 = 营火等级 + 10；区域上限（12 / 21 / 30）由各区第 5 关解锁；Lv.5 突破、Lv.10 觉醒。\n\n"
		+ "【快捷键】\n"
		+ "1—8 切换页面；Esc 逐层返回。")

func show_offline() -> void:
	show_modal("离线收益", "", "继续旅程", Callable(), false, true)

func _confirm_new_game() -> void:
	_confirm_reset()

## 测试期的「重置进度」：两步确认（点按钮 → 确定重置），重置前的进度会被单独备份。
## 备份文件名带时间戳，不会被每 10 秒的自动存档覆盖，所以「恢复」永远找得回来。
func _confirm_reset() -> void:
	show_modal("确定重置吗？",
		"重置将清空当前旅团、资源、营火、成就与远征进度，并重掷大厅新人。\n\n重置前会自动留存一份独立备份，可随时恢复；窗口与显示设置不受影响。",
		"确定重置", func(): new_game_requested.emit(), true)


func _format_backup_hint() -> String:
	if not restore_available:
		return "暂无备份，重开或导入旅团时自动留存"
	var ts := int(backup_info.get("unix", 0))
	if ts > 0:
		var tz_bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		var dt := Time.get_datetime_dict_from_unix_time(ts + tz_bias)
		return "最近留存：%04d-%02d-%02d %02d:%02d · 可随时恢复" % [
			int(dt.year), int(dt.month), int(dt.day), int(dt.hour), int(dt.minute)]
	return "已有上次旅团备份，可随时恢复"


func _refresh_archive_meta() -> void:
	if not pages.has("settings") or not pages.settings.has_method("show_archive_meta") or presentation.is_empty():
		return
	var day_num := maxi(1, int(presentation.get("journey_day", 1)))
	var camp_lv := int(presentation.get("camp", {}).get("level", 1))
	var members_dict: Dictionary = presentation.get("members", {})
	var owned := 0
	for entry in members_dict.values():
		if entry is Dictionary and bool(entry.get("owned", false)):
			owned += 1
	var region_idx := int(presentation.get("region", 0)) + 1
	var stage_num := int(presentation.get("stage", 1))
	pages.settings.show_archive_meta("建营第 %d 日 · 营火 Lv.%d · 旅团 %d 人 · 第 %d-%d 关" % [
		day_num, camp_lv, maxi(1, owned), region_idx, stage_num])


func _prompt_export_save() -> void:
	if bool(presentation.get("economy", {}).get("test_mode", false)):
		show_message("经济测试期间不导出存档；请先关闭经济测试再导出正式进度。")
		return
	if DisplayServer.get_name() == "headless":
		return
	var dt := Time.get_datetime_dict_from_system()
	var default_name := "expedition_backup_%04d%02d%02d_%02d%02d.json" % [
		int(dt.year), int(dt.month), int(dt.day), int(dt.hour), int(dt.minute)]
	DisplayServer.file_dialog_show(
		"导出旅团存档",
		ProjectSettings.globalize_path("user://"),
		default_name,
		false,
		DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
		PackedStringArray(["*.json ; 旅团存档 (JSON)"]),
		func(status: bool, selected_paths: PackedStringArray, _filter_index: int):
			if status and not selected_paths.is_empty():
				var dest := String(selected_paths[0])
				if not dest.to_lower().ends_with(".json"):
					dest += ".json"
				export_save_requested.emit(dest))


func _prompt_import_save() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.file_dialog_show(
		"选择要导入的旅团存档",
		ProjectSettings.globalize_path("user://"),
		"",
		false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.json ; 旅团存档 (JSON)"]),
		func(status: bool, selected_paths: PackedStringArray, _filter_index: int):
			if status and not selected_paths.is_empty():
				var src := String(selected_paths[0])
				show_modal(
					"导入外部存档？",
					"将从「%s」读取进度并覆盖当前存档。\n\n覆盖前会自动留存当前进度备份，可随时回溯。" % src.get_file(),
					"确认导入",
					func(): import_save_requested.emit(src),
					true))


func _confirm_restore() -> void:
	if not restore_available:
		show_modal("没有可恢复的备份", "尚未留存旧档备份。\n重置或导入存档时会自动备份当前进度。")
		return
	show_modal("恢复重置前的进度？",
		"将读取最近一次重置前留存的旅团备份并覆盖当前进度。\n\n覆盖前当前进度也会自动留底。",
		"确定恢复", func(): restore_requested.emit(), true)


func reset_session() -> void:
	expedition.reset_preparation()
	floating_status.clear_activity()
	if pages.has("camp") and pages.camp.has_method("open_drawer"):
		pages.camp.open_drawer("")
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
	if camp_dock != null:
		camp_dock.advance_game_clock(delta)

static func _is_idle_onboarding_notice(text: String) -> bool:
	return text.begins_with("点击营地设施进行管理") or text.begins_with("新旅团已建立")

func show_message(value: String) -> void:
	events.append(value)
	if events.size() > 40:
		events.pop_front()
	# Never pop unsolicited top-of-page notifications; only surface critical save failures along the bottom margin.
	if expedition != null and expedition.battle_layer != null and is_instance_valid(expedition.battle_layer.battle_notice):
		expedition.battle_layer.battle_notice.hide()
	if not (refs.has("toast") and is_instance_valid(refs.toast)):
		return
	if management_window != null and management_window.visible and value.contains("保存失败"):
		refs.toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		refs.toast.offset_left = -280.0
		refs.toast.offset_right = 280.0
		refs.toast.offset_bottom = -10.0
		refs.toast.offset_top = -42.0
		refs.toast.text = value
		refs.toast.tooltip_text = value
		refs.toast.show()
		refs.toast.get_node("MessageTimer").start()
	else:
		refs.toast.hide()

func set_save_status(text: String, failed: bool) -> void:
	save_status = text
	save_failed = failed
	refs.save.tooltip_text = "保存 · " + text
	_refresh_save_status()

func _refresh_save_status() -> void:
	var testing:=bool(presentation.get("economy",{}).get("test_mode",false))
	var status := "每 10 秒及退出时自动保存" if save_status == "每 10 秒自动保存" else save_status
	if testing:status="经济测试中 · 暂停保存进度"
	refs.settings_save.text = status
	refs.settings_save.add_theme_color_override("font_color", UI.ORANGE if save_failed or testing else UI.MUTED)
	if pages.has("settings") and pages.settings.has_method("sync_archive_preview"):
		pages.settings.sync_archive_preview(save_failed, testing, restore_available)

func apply_preferences(values: Dictionary) -> void:
	var environment: Variant = values.get("camp_environment", {})
	pages.settings.set_developer_mode(environment is Dictionary and environment.get("developer", false) == true)
	var thunder: Variant = values.get("thunder_enabled", true)
	refs.thunder.set_pressed_no_signal(thunder if thunder is bool else true)
	camp_dock.set_thunder_enabled(refs.thunder.button_pressed)
	var ambient_audio_pref: Variant = values.get("ambient_audio_enabled", true)
	var amb_on: bool = ambient_audio_pref if ambient_audio_pref is bool else true
	if refs.has("ambient_audio"):
		refs.ambient_audio.set_pressed_no_signal(amb_on)
	camp_dock.set_ambient_audio_enabled(amb_on)
	var stored_chronicle: Variant = values.get("climate_chronicle", {})
	if stored_chronicle is Dictionary:
		var ph: Variant = stored_chronicle.get("phenomena", [])
		var tm: Variant = stored_chronicle.get("terms", [])
		var oc: Variant = stored_chronicle.get("occasions", [])
		climate_chronicle = {
			"phenomena": ph.duplicate() if ph is Array else [],
			"terms": tm.duplicate() if tm is Array else [],
			"occasions": oc.duplicate() if oc is Array else [],
		}
		if codex_page != null and codex_page.has_method("set_climate_chronicle"):
			codex_page.set_climate_chronicle(climate_chronicle)
	camp_dock.restore_environment(values)
	var pinned: Variant = values.get("pinned", false)
	var dock_pin: Variant = values.get("dock_pinned", true)
	var motion: Variant = values.get("reduce_motion", false)
	var saved_fps: Variant = values.get("fps_cap", 60)
	var saved_vol: Variant = values.get("master_volume", 100)
	var saved_sfx: Variant = values.get("ui_sfx_enabled", true)
	fps_cap = 30 if (saved_fps is int or saved_fps is float) and int(saved_fps) <= 30 else 60
	master_volume = clampi(int(saved_vol), 0, 100) if (saved_vol is int or saved_vol is float) else 100
	if master_volume > 0:
		_last_nonzero_volume = master_volume
	ui_sfx_enabled = saved_sfx if saved_sfx is bool else true
	pages.settings.show_fps(fps_cap)
	if refs.has("dock_pinned"):
		refs.dock_pinned.set_pressed_no_signal(dock_pin if dock_pin is bool else true)
	refs.pinned.set_pressed_no_signal(pinned if pinned is bool else false)
	refs.motion.set_pressed_no_signal(motion if motion is bool else false)
	if refs.has("master_volume"):
		refs.master_volume.set_value_no_signal(float(master_volume))
	if refs.has("ui_sfx"):
		refs.ui_sfx.set_pressed_no_signal(ui_sfx_enabled)
	pages.settings._sync_switches()
	pages.settings.show_volume(master_volume)
	if ui_audio != null and ui_audio.has_method("set_enabled"):
		ui_audio.set_enabled(ui_sfx_enabled)
	_apply_master_volume()
	_apply_fps_cap()
	_sync_portrait_playback()
	window_mode.set_dock_pinned(refs.dock_pinned.button_pressed if refs.has("dock_pinned") else true)
	window_mode.set_pinned(management_window, refs.pinned.button_pressed)
	# Old DPI overrides must not become camp-size preferences.
	var scale: Variant = values.get("dock_scale", 0.0)
	var index := SCALE_OPTIONS.find(float(scale)) if scale is float or scale is int else 0
	refs.ui_scale.select(maxi(index, 0))
	window_mode.set_scale(SCALE_OPTIONS[maxi(index, 0)])
	pages.settings.sync_display_preview(
		SCALE_OPTIONS[maxi(index, 0)],
		refs.pinned.button_pressed,
		refs.motion.button_pressed,
		refs.dock_pinned.button_pressed if refs.has("dock_pinned") else true)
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
	if codex_page != null:
		codex_page.set_motion_enabled(enabled)
	if surface_effects != null:
		surface_effects.set_enabled(enabled)
	if motion_feedback != null:
		motion_feedback.set_enabled(enabled)
	pages.camp.set_motion_enabled(enabled)
	pages.almanac.set_motion_enabled(enabled)
	if pages.has("pvp") and pages.pvp.has_method("set_motion_enabled"):
		pages.pvp.set_motion_enabled(enabled)
	if pages.has("settings") and pages.settings.has_method("set_motion_enabled"):
		pages.settings.set_motion_enabled(enabled)
	refs.offline_receipt.set_motion_enabled(enabled)
	if is_instance_valid(expedition):expedition.set_motion_enabled(enabled)
	if refs.has("roster_browser"):
		refs.roster_browser.set_motion_enabled(enabled)
	if refs.has("enemy_gallery"):
		refs.enemy_gallery.set_motion_enabled(enabled)

func get_preferences() -> Dictionary:
	var amb_enabled: bool = refs.ambient_audio.button_pressed if refs.has("ambient_audio") else camp_dock.ambient_audio_enabled
	return {
		"pinned": refs.pinned.button_pressed,
		"dock_pinned": refs.dock_pinned.button_pressed if refs.has("dock_pinned") else true,
		"thunder_enabled": refs.thunder.button_pressed,
		"ambient_audio_enabled": amb_enabled,
		"reduce_motion": refs.motion.button_pressed,
		"dock_scale": window_mode.ui_scale,
		"fps_cap": fps_cap,
		"master_volume": master_volume,
		"ui_sfx_enabled": ui_sfx_enabled,
		"camp_clock_offset": camp_dock.clock_offset_seconds,
		"climate_chronicle": climate_chronicle.duplicate(true),
		"camp_environment": {"calendar_version": 2, "origin": camp_dock.calendar.origin, "developer": pages.settings.advanced_open,
			"season": camp_dock.calendar.season_override, "weather": camp_dock.calendar.weather_override,
			"overrides": camp_dock.calendar.overrides.duplicate(),
			"leaf_piles": camp_dock.scenery.get_node("FallingLeaves").snapshot(camp_dock.conditions.day),
			"transition": camp_dock.weather.snapshot(camp_dock.conditions.day)}}

func _apply_page_chrome(key: String, in_battle := false) -> void:
	var almanac_open := key == "almanac"
	var camp_open := key == "camp"
	var map_open := key == "expedition" and not in_battle
	var shrine_open := key == "achievements"
	var settings_open := key == "settings"
	refs.management.self_modulate.a = 0.0 if (almanac_open or camp_open) else 1.0
	if refs.has("camp_backdrop"):
		var hide_backdrop: bool = camp_open and pages.camp.has_method("is_full_interior_open") and bool(pages.camp.is_full_interior_open())
		refs.camp_backdrop.visible = camp_open and not hide_backdrop
	if refs.has("window_drag_strip"):
		refs.window_drag_strip.visible = not in_battle
	if in_battle:
		refs.management.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		return
	var frame := preload("res://assets/ui/samurai/frame.tres").duplicate()
	if map_open:
		# Edge-to-edge military campaign scroll: full-bleed map, zero top bar.
		frame.style_variant = "scroll_dark"
		frame.bg_color = Color("2b231b")
		frame.border_color = Color("6b563c")
		frame.content_margin_left = 0.0
		frame.content_margin_right = 0.0
		frame.content_margin_bottom = 0.0
		frame.content_margin_top = 0.0
	elif shrine_open:
		# Warm walnut-cedar shrine ema wall filling the entire window.
		frame.style_variant = "wood_board"
		frame.bg_color = Color("463729")
		frame.border_color = Color("7b6244")
		frame.content_margin_left = 10.0
		frame.content_margin_right = 10.0
		frame.content_margin_top = 10.0
		frame.content_margin_bottom = 10.0
	elif settings_open:
		# Edge-to-edge 1120x700 pixel walnut study desk & dual-page open washi ledger.
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 0.0)
	elif camp_open:
		# Edge-to-edge 1120x700 living pixel courtyard & full-bleed Kura / Tea House interiors (zero margin leak).
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 0.0)
	elif almanac_open:
		# Full-bleed living weather sky & mountain silhouette right to the top edge.
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 10.0)
		frame.content_margin_top = 8.0
	elif key == "codex":
		# Edge-to-edge 1120x700 walnut study desk & borderless washi pixel specimen folio.
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 0.0)
	elif key == "roster":
		# Full-bleed edge-to-edge Japanese Residence Interior hall!
		frame.style_variant = "ledger"
		frame.bg_color = Color("ede4cf")
		frame.eave_color = Color("4e3e31")
		frame.border_color = Color("927858")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 0.0)
	else:
		# Handcrafted washi ledger filling the entire window cleanly.
		frame.style_variant = "ledger"
		frame.bg_color = {
			"roster": Color("ede4cf"),
			"pvp": Color("e7ddc6"),
		}.get(key, Color("ece3ce"))
		frame.eave_color = {
			"roster": Color("4e3e31"),
			"pvp": Color("5a3b30"),
		}.get(key, Color("574332"))
		frame.border_color = Color("927858")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 10.0)
	refs.management.add_theme_stylebox_override("panel", frame)
	if achievement_page != null and achievement_page.has_method("set_shrine_theme"):
		achievement_page.set_shrine_theme(shrine_open)
	var surface_mode := "sky" if almanac_open else ("pixel" if camp_open else ("dark" if (map_open or shrine_open or settings_open) else "light"))
	if refs.has("toast") and is_instance_valid(refs.toast):
		refs.toast.hide()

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

func _handle_back_action(allow_close_window := true) -> bool:
	if modal.visible:
		_close_modal()
		return true
	if management_window.visible and active_page == "expedition" and expedition != null and expedition.has_method("handle_back") and expedition.handle_back():
		return true
	if management_window.visible and expedition.formation.is_visible_in_tree():
		expedition.close_formation()
		expedition.team_button.grab_focus()
		return true
	if management_window.visible and active_page == "roster" and refs.enemy_gallery.visible:
		pages.roster.show_monsters(false, true)
		return true
	if management_window.visible and active_page == "roster" and refs.roster_browser.has_method("is_drawer_open") and refs.roster_browser.is_drawer_open():
		_roster_drawer_pinned = false
		refs.roster_browser.set_drawer_open(false, true)
		if ui_audio != null:
			ui_audio.play("paper", -18.0)
		return true
	if management_window.visible and active_page == "codex" and codex_page != null and codex_page.handle_escape():
		return true
	if management_window.visible and active_page == "camp" and pages.camp.has_method("handle_escape") and pages.camp.handle_escape():
		return true
	if management_window.visible and active_page == "almanac" and pages.almanac.has_method("handle_escape") and pages.almanac.handle_escape():
		return true
	if not allow_close_window:
		return false
	if management_window.visible:
		_return_to_camp()
	else:
		_show_menu()
	return true


func _handle_page_shortcuts(event: InputEventKey, viewport: Viewport) -> bool:
	if not management_window.visible:
		return false
	var focus_owner := viewport.gui_get_focus_owner()
	var kc := event.keycode
	if active_page == "roster" and pages.has("roster") and pages.roster.hall_stage != null and not refs.enemy_gallery.visible:
		var hall = pages.roster.hall_stage
		if kc == KEY_UP or kc == KEY_W:
			if hall.current_floor < hall.floor_count() - 1:
				hall.go_to_floor(hall.current_floor + 1, true)
				return true
		elif kc == KEY_DOWN or kc == KEY_S:
			if hall.current_floor > 0:
				hall.go_to_floor(hall.current_floor - 1, true)
				return true
		elif kc == KEY_LEFT or kc == KEY_A or kc == KEY_RIGHT or kc == KEY_D:
			var vids: Array[String] = hall.ordered_floor_visuals()
			if not vids.is_empty():
				var step := -1 if (kc == KEY_LEFT or kc == KEY_A) else 1
				var cur_idx := vids.find(selected_visual)
				var next_idx := 0 if (cur_idx < 0 and step > 0) else (vids.size() - 1 if cur_idx < 0 else posmod(cur_idx + step, vids.size()))
				_on_hall_character_clicked(vids[next_idx])
				return true
		elif kc == KEY_Q or kc == KEY_E or (kc == KEY_TAB and not (focus_owner is BaseButton) and not (focus_owner is TabBar)):
			if refs.has("roster_browser") and refs.roster_browser.is_drawer_open() and refs.roster_browser.journal_tabs != null:
				var tabs: TabBar = refs.roster_browser.journal_tabs
				if tabs.tab_count >= 2 and not tabs.is_tab_disabled(1):
					tabs.current_tab = 1 - tabs.current_tab
					return true
		elif (kc == KEY_SPACE or kc == KEY_ENTER) and not (focus_owner is BaseButton):
			if refs.has("roster_browser") and refs.roster_browser.is_drawer_open():
				var tab_idx: int = refs.roster_browser.journal_tabs.current_tab if refs.roster_browser.journal_tabs != null else 0
				var btn: Button = refs.upgrade if tab_idx == 0 else refs.forge
				if btn != null and btn.visible and not btn.disabled:
					btn.pressed.emit()
					return true
	elif active_page == "camp" and pages.has("camp"):
		var camp = pages.camp
		if kc == KEY_LEFT or kc == KEY_A or kc == KEY_RIGHT or kc == KEY_D:
			var delta := -1 if (kc == KEY_LEFT or kc == KEY_A) else 1
			if camp.active_drawer == "visitors" and camp.has_method("step_teahouse_candidate"):
				if camp.step_teahouse_candidate(delta):
					return true
			var order := ["store", "expansion", "visitors", "neighbors"]
			if camp.active_drawer.is_empty():
				if ui_audio != null:
					ui_audio.play("wood", -16.0)
				camp.open_drawer("store" if delta < 0 else "visitors")
				return true
			var idx := order.find(camp.active_drawer)
			if idx >= 0:
				var next_idx := clampi(idx + delta, 0, order.size() - 1)
				if next_idx != idx:
					if ui_audio != null:
						ui_audio.play("paper", -16.0)
					camp.open_drawer(order[next_idx])
					return true
		elif (kc == KEY_UP or kc == KEY_W) and camp.active_drawer.is_empty():
			if ui_audio != null:
				ui_audio.play("wood", -16.0)
			camp.open_drawer("expansion")
			return true
		elif kc == KEY_R and camp.active_drawer == "visitors":
			if camp.swap != null and camp.swap.visible and not camp.swap.disabled:
				camp.swap.pressed.emit()
				return true
		elif kc == KEY_L and camp.active_drawer == "store":
			if camp.has_method("set_ledger_open"):
				if ui_audio != null:
					ui_audio.play("paper", -16.0)
				camp.set_ledger_open(not camp.ledger_open)
				return true
		elif kc == KEY_SPACE and not (focus_owner is BaseButton):
			if camp.active_drawer == "expansion" and refs.has("camp_upgrade") and refs.camp_upgrade != null and refs.camp_upgrade.visible and not refs.camp_upgrade.disabled:
				refs.camp_upgrade.pressed.emit()
				return true
			if camp.active_drawer == "visitors" and camp.recruit_drawer_open and camp.recruit_dossier != null and camp.recruit_dossier._recruit_btn != null and not camp.recruit_dossier._recruit_btn.disabled and (not camp.recruit_dossier.has_method("is_full_redirect") or not camp.recruit_dossier.is_full_redirect()):
				camp.recruit_dossier._recruit_btn.pressed.emit()
				return true
	elif active_page == "codex" and codex_page != null:
		return codex_page.handle_shortcut(event, viewport)
	elif active_page == "expedition" and expedition != null:
		if not expedition.battle_running:
			if kc == KEY_F or kc == KEY_B:
				expedition._toggle_formation()
				return true
			elif kc == KEY_C and expedition.chapter_bar != null and expedition.chapter_bar.visible:
				expedition._toggle_chapter_popup()
				return true
			elif kc == KEY_H and expedition.frontier_button != null and expedition.frontier_button.visible:
				expedition._jump_to_frontier()
				return true
			elif kc == KEY_SPACE and not (focus_owner is BaseButton):
				if expedition.request_start_if_ready():
					return true
	elif active_page == "settings" and pages.has("settings"):
		if kc == KEY_Q or kc == KEY_BRACKETLEFT:
			if pages.settings.has_method("step_section"):
				pages.settings.step_section(-1)
				return true
		elif kc == KEY_E or kc == KEY_BRACKETRIGHT:
			if pages.settings.has_method("step_section"):
				pages.settings.step_section(1)
				return true
	elif active_page == "pvp" and pages.has("pvp"):
		if (kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_KP_ENTER) and not (focus_owner is BaseButton):
			if pages.pvp.has_method("trigger_manage") and pages.pvp.trigger_manage():
				return true
	elif active_page == "almanac" and pages.has("almanac"):
		if pages.almanac.has_method("handle_shortcut") and pages.almanac.handle_shortcut(event):
			return true
	return false


func _handle_input(event: InputEvent, viewport: Viewport) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_XBUTTON1:
			if _handle_back_action(true):
				viewport.set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if modal.visible:
				_close_modal()
				viewport.set_input_as_handled()
				return
			if not management_window.visible or viewport.gui_get_focus_owner() is LineEdit:
				return
			# Preserve formation slot right-click removal in expedition!
			if active_page == "expedition":
				var click_pos: Vector2 = mb.position
				if expedition.party_panel != null and expedition.party_panel.is_visible_in_tree() and expedition.party_panel.get_global_rect().has_point(click_pos):
					return
				if expedition.formation.is_visible_in_tree() and expedition.formation.get_global_rect().has_point(click_pos):
					return
			if _handle_back_action(false):
				viewport.set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		_handle_back_action(true)
		viewport.set_input_as_handled()
		return
	if modal.visible or viewport.gui_get_focus_owner() is LineEdit:
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if event.keycode >= KEY_1 and event.keycode < KEY_1 + PAGE_NAMES.size():
		_navigate(PAGE_NAMES.keys()[event.keycode - KEY_1])
		viewport.set_input_as_handled()
		return
	if _handle_page_shortcuts(event, viewport):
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
		"roster", "expedition", "settings", "achievements", "codex":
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
