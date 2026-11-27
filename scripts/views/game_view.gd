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
const SeasonalSlipToast = preload("res://scripts/views/seasonal_slip_toast.gd")
const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const PAGE_NAMES := Glossary.PAGE_SHORT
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
var services: AppServices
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
var seasonal_slip_mgmt: Control
var seasonal_slip_dock: Control
var _seasonal_slip_primed := false
var _last_slip_day := -1
var _last_slip_occ := ""
var _last_slip_term := ""
var _last_slip_spell := ""
var _seen_phenom_slips: Dictionary = {}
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
var talent_talisman_btn: Button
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
	if pages.has("settings") and pages.settings.has_method("bind_feedback"):
		pages.settings.bind_feedback(ui_audio, motion_feedback)
	for browser in [refs.roster_browser, refs.enemy_gallery]:
		browser.character_presented.connect(func(): motion_feedback.reveal(browser.portrait_view))
	window_mode.layout_changed.connect(_adapt_layout)
	window_mode.configure(get_window(), management_window, dialog_window)
	window_mode.menu_action_requested.connect(handle_desktop_action)
	window_mode.preferences_changed.connect(_save_settings)
	_register_core_services()
	_refresh()
	_return_to_camp()


func _services() -> AppServices:
	if services != null:
		return services
	var resolved := AppServices.of(self)
	if resolved != null:
		services = resolved
		return services
	services = AppServices.new()
	return services


func bind_services(app_services: AppServices) -> void:
	if app_services == null:
		return
	if services != null and services != app_services:
		services.pages.clear()
		services.input.clear()
		services.notifications.clear_presenters()
	services = app_services
	_register_core_services()


func _register_core_services() -> void:
	var svc := _services()
	InputActions.ensure_registered()
	svc.notifications.bind_presenters(Callable(self, "_present_toast_notice"), Callable(self, "_present_seasonal_slip"))
	var camp_amb: Node = camp_dock.ambient_audio if is_instance_valid(camp_dock) and "ambient_audio" in camp_dock else null
	var exp_amb: Node = expedition.ambient_audio if is_instance_valid(expedition) and "ambient_audio" in expedition else null
	var thunder: Node = camp_dock.thunder if is_instance_valid(camp_dock) and "thunder" in camp_dock else null
	svc.audio.bind_backends(ui_audio, camp_amb, exp_amb, thunder)
	svc.pages.clear()
	if is_instance_valid(camp_dock):
		svc.pages.register("camp_dock", camp_dock, {"is_page": false})
	for nav_key in ["roster", "forge", "camp", "achievements", "pvp"]:
		if nav.has(nav_key) and is_instance_valid(nav[nav_key]):
			svc.pages.register("nav_" + nav_key, nav[nav_key], {"is_page": false})
	if is_instance_valid(surface_effects):
		svc.pages.register("surface_effects", surface_effects, {"is_page": false, "motion_method": &"set_enabled"})
	if is_instance_valid(motion_feedback):
		svc.pages.register("motion_feedback", motion_feedback, {"is_page": false, "motion_method": &"set_enabled"})
	if pages.has("camp"):
		svc.pages.register("camp", pages.camp, {
			"audio_domain": AudioService.DOMAIN_CAMP,
			"env_adapter": func(node: Node, env: Dictionary) -> void:
				if node.has_method("set_environment"):
					node.set_environment(
						env.daylight, int(env.season), float(env.sky_z), float(env.wind),
						float(env.minute), int(env.weather), float(env.rain_rate), float(env.snow_rate),
						float(env.snow_depth), float(env.wetness), env.storm, float(env.moon_phase),
						env.phenomena_vec, env.celestial_vec, float(env.frost))
				var c_env: Dictionary = env.get("npc_env", {})
				if not c_env.is_empty():
					if node.has_method("set_npc_env_context"):
						node.set_npc_env_context(env.daylight, c_env, int(env.season))
					elif "neighbors_panel" in node and node.neighbors_panel != null:
						node.neighbors_panel.set_environment(env.daylight, c_env, int(env.season))
				if node.has_method("set_occasion"):
					node.set_occasion(String(env.festival_id), String(env.event_id), String(env.term_decor)),
		})
	if pages.has("forge"):
		svc.pages.register("forge", pages.forge, {
			"audio_domain": AudioService.DOMAIN_FORGE,
			"env_adapter": func(node: Node, env: Dictionary) -> void:
				var c_env: Dictionary = env.get("npc_env", {})
				if not c_env.is_empty() and node.has_method("set_npc_environment"):
					node.set_npc_environment(env.daylight, c_env, int(env.season)),
		})
	if pages.has("bag"):
		svc.pages.register("bag", pages.bag, {"audio_domain": AudioService.DOMAIN_SHOP})
	if pages.has("shop"):
		svc.pages.register("shop", pages.shop, {"audio_domain": AudioService.DOMAIN_SHOP})
	if pages.has("almanac"):
		svc.pages.register("almanac", pages.almanac)
	if pages.has("pvp"):
		svc.pages.register("pvp", pages.pvp)
	if pages.has("roster"):
		svc.pages.register("roster", pages.roster, {"extra_motion_method": &"set_npc_motion_enabled"})
	if pages.has("settings"):
		svc.pages.register("settings", pages.settings)
	if is_instance_valid(achievement_page):
		svc.pages.register("achievements", achievement_page, {"audio_domain": AudioService.DOMAIN_ACHIEVEMENT})
	if is_instance_valid(codex_page):
		svc.pages.register("codex", codex_page, {"audio_domain": AudioService.DOMAIN_CODEX})
	if is_instance_valid(expedition):
		svc.pages.register("expedition", expedition)
	if is_instance_valid(floating_status):
		svc.pages.register("floating_status", floating_status, {
			"is_page": false,
			"motion_method": &"",
			"env_adapter": func(node: Node, env: Dictionary) -> void:
				if node.has_method("set_environment"):
					node.set_environment(env.daylight, int(env.season), int(env.weather), float(env.snow_depth), int(env.camp_level)),
		})
	if is_instance_valid(seasonal_slip_mgmt):
		svc.pages.register("seasonal_slip_mgmt", seasonal_slip_mgmt, {"is_page": false})
	if is_instance_valid(seasonal_slip_dock):
		svc.pages.register("seasonal_slip_dock", seasonal_slip_dock, {"is_page": false})
	if refs.has("offline_receipt") and is_instance_valid(refs.offline_receipt):
		svc.pages.register("offline_receipt", refs.offline_receipt, {"is_page": false})
	if refs.has("roster_browser") and is_instance_valid(refs.roster_browser):
		svc.pages.register("roster_browser", refs.roster_browser, {"is_page": false})
	if refs.has("enemy_gallery") and is_instance_valid(refs.enemy_gallery):
		svc.pages.register("enemy_gallery", refs.enemy_gallery, {"is_page": false})
	_register_back_handlers(svc.input)


func _register_back_handlers(router: InputRouter) -> void:
	router.clear()
	router.register_back_handler(&"modal", InputRouter.PRIORITY_MODAL, func() -> bool:
		if modal != null and modal.visible:
			_close_modal()
			return true
		return false)
	router.register_back_handler(&"expedition_formation", InputRouter.PRIORITY_OVERLAY, func() -> bool:
		if not management_window.visible:
			return false
		if active_page == "expedition" and expedition != null and expedition.has_method("handle_back") and expedition.handle_back():
			return true
		if expedition != null and expedition.formation != null and expedition.formation.is_visible_in_tree():
			expedition.close_formation()
			expedition.team_button.grab_focus()
			return true
		return false)
	router.register_back_handler(&"active_page_escape", InputRouter.PRIORITY_PAGE, func() -> bool:
		if not management_window.visible:
			return false
		if active_page == "expedition":
			return false
		if _services().pages.dispatch_escape(active_page):
			return true
		if active_page == "roster":
			if refs.enemy_gallery.visible:
				pages.roster.show_monsters(false, true)
				return true
			if refs.roster_browser.has_method("is_drawer_open") and refs.roster_browser.is_drawer_open():
				_roster_drawer_pinned = false
				refs.roster_browser.set_drawer_open(false, true)
				_services().bus.emit_audio(AudioService.DOMAIN_RESIDENCE, "drawer_close")
				return true
		return false)
	router.register_back_handler(&"shop_return_to_camp", InputRouter.PRIORITY_PAGE_FALLBACK, func() -> bool:
		if management_window.visible and active_page == "shop" and pages.has("shop"):
			if pages.has("camp") and pages.camp.has_method("open_drawer"):
				pages.camp.open_drawer("")
			_navigate("camp")
			return true
		return false)
	router.register_back_handler(&"window_close", InputRouter.PRIORITY_WINDOW, func() -> bool:
		if management_window.visible:
			_return_to_camp()
			return true
		return false, true)
	router.register_back_handler(&"dock_menu", InputRouter.PRIORITY_DOCK, func() -> bool:
		_show_menu()
		return true, true)

func _bind_scene() -> void:
	refs = Bindings.collect(self, "game_ref")
	pages = Bindings.collect(self, "game_page")
	camp_dock = $CampDock
	pages.camp.recruit_requested.connect(func(id: String): action_requested.emit("recruit", id))
	pages.camp.inspect_requested.connect(_inspect_lobby_candidate)
	if pages.camp.has_signal("npc_interact_requested"):
		pages.camp.npc_interact_requested.connect(_dispatch_npc_interact)
	if pages.camp.has_signal("bag_item_use_requested"):
		pages.camp.bag_item_use_requested.connect(func(item_id: String):
			action_requested.emit("bag_use", item_id))
	if pages.camp.has_signal("npc_codex_requested"):
		pages.camp.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id, "camp"))
	if pages.camp.has_signal("npc_welcome_acknowledged"):
		pages.camp.npc_welcome_acknowledged.connect(func(tier: int):
			action_requested.emit("npc_welcome_ack", str(tier)))
	if pages.camp.has_signal("festival_ritual_requested"):
		pages.camp.festival_ritual_requested.connect(func(occasion_id: String):
			action_requested.emit("camp_festival_ritual", occasion_id))
	if pages.camp.has_signal("almanac_requested"):
		pages.camp.almanac_requested.connect(func():
			_navigate("almanac"))
	if pages.camp.has_signal("forge_smelt_requested"):
		pages.camp.forge_smelt_requested.connect(func(mat_id: String):
			_open_forge_station("smelt", "", mat_id))
	if pages.camp.has_signal("hero_inspect_requested"):
		pages.camp.hero_inspect_requested.connect(func(member_id: String):
			_open_party_management(roster_team, member_id))
	if pages.has("roster") and pages.roster.has_signal("floor_audio_requested"):
		pages.roster.floor_audio_requested.connect(func(kind: String):
			if ui_audio != null:
				ui_audio.play_residence(kind))
	if pages.has("roster") and pages.roster.has_signal("npc_interact_requested"):
		pages.roster.npc_interact_requested.connect(_dispatch_npc_interact)
	if pages.has("roster") and pages.roster.has_signal("npc_codex_requested"):
		pages.roster.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id, "roster"))
	if pages.has("roster") and pages.roster.has_signal("npc_veranda_requested"):
		pages.roster.npc_veranda_requested.connect(_open_neighbor_from_dock)
	if pages.has("pvp") and pages.pvp.has_signal("npc_interact_requested"):
		pages.pvp.npc_interact_requested.connect(func(npc_id: String, verb: String):
			if ui_audio != null:
				ui_audio.play("paper", -16.0)
			_dispatch_npc_interact(npc_id, verb))
	if pages.has("pvp") and pages.pvp.has_signal("npc_codex_requested"):
		pages.pvp.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id, "pvp"))
	if pages.has("pvp") and pages.pvp.has_signal("npc_veranda_requested"):
		pages.pvp.npc_veranda_requested.connect(_open_neighbor_from_dock)
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.character_clicked.connect(_on_hall_character_clicked)
		pages.roster.hall_stage.empty_clicked.connect(_on_hall_empty_clicked)
		pages.roster.hall_stage.floor_changed.connect(func(_idx: int, _total: int):
			if pages.roster.hall_stage.last_floor_change_manual and active_page == "roster" and refs.has("roster_browser") and refs.roster_browser.has_method("is_drawer_open") and refs.roster_browser.is_drawer_open():
				_roster_drawer_pinned = false
				refs.roster_browser.set_drawer_open(false, true))
	if refs.has("roster_browser"):
		if refs.roster_browser.has_signal("tab_audio_requested"):
			refs.roster_browser.tab_audio_requested.connect(func(kind: String):
				if ui_audio != null:
					ui_audio.play_residence(kind))
		refs.roster_browser.drawer_closed.connect(func():
			_roster_drawer_pinned = false
			if ui_audio != null:
				ui_audio.play_residence("drawer_close"))
	pages.almanac.bind_window(refs.management_surface.get_node("WeatherSky"), refs.management_surface.get_node("CardRain"), refs.get("close_window"))
	if pages.almanac.has_signal("page_turned"):
		pages.almanac.page_turned.connect(func(kind: String):
			if ui_audio != null:
				ui_audio.play_almanac(kind))
	if pages.almanac.has_signal("weather_prayer_toggled"):
		pages.almanac.weather_prayer_toggled.connect(func(mode: String):
			if is_instance_valid(camp_dock) and camp_dock.has_method("set_weather_prayer"):
				camp_dock.set_weather_prayer(mode))
	_mount_seasonal_slips()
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
	# Borderless handmade-washi semantic Toast slip (replaces legacy 1px bordered box!)
	refs.toast.add_theme_stylebox_override("normal", UI.floating_slip(18.0, 16.0, 7.0))
	refs.toast.add_theme_color_override("font_color", UI.INK)
	refs.toast.draw.connect(func():
		var ts: Vector2 = refs.toast.size
		if ts.x > 16.0 and ts.y > 8.0:
			var msg := String(refs.toast.text)
			var accent: Color = UI.SEAL
			if msg.contains("成功") or msg.contains("已保存") or msg.contains("已导出") or msg.contains("已导入") or msg.contains("达成"):
				accent = UI.GREEN
			elif msg.contains("上限") or msg.contains("不足") or msg.contains("提示"):
				accent = UI.GOLD
			refs.toast.draw_rect(Rect2(2.0, 0.0, ts.x - 4.0, 1.0), Color(1.0, 0.99, 0.96, 0.92))
			refs.toast.draw_rect(Rect2(0.0, 3.0, 3.0, ts.y - 6.0), accent))
	refs.home.pressed.connect(_return_to_camp)
	refs.camp_shortcut.pressed.connect(_toggle_navigate.bind("camp"))
	for key in nav:
		nav[key].pressed.connect(_toggle_navigate.bind(key))
	if pages.has("forge"):
		pages.forge.forge_action_requested.connect(func(act: String, payload: String):
			action_requested.emit(act, payload))
		if pages.forge.has_signal("bag_item_use_requested"):
			pages.forge.bag_item_use_requested.connect(func(item_id: String):
				action_requested.emit("bag_use", item_id))
		pages.forge.npc_interact_requested.connect(_dispatch_npc_interact)
		pages.forge.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id, "forge"))
		pages.forge.camp_expand_requested.connect(func():
			_navigate("camp")
			if pages.camp.has_method("open_drawer"):
				pages.camp.open_drawer("expansion"))
		if pages.forge.has_signal("camp_requested"):
			pages.forge.camp_requested.connect(func():
				_navigate("camp"))
	if pages.has("bag"):
		pages.bag.bag_action_requested.connect(func(act: String, payload: String):
			if act == "bag_use" and payload == "weather_incense":
				var w_cat := _live_weather_category()
				action_requested.emit(act, "weather_incense@%s:1" % w_cat)
			else:
				action_requested.emit(act, payload))
		pages.bag.shop_requested.connect(func(tab: String):
			_navigate("camp")
			if pages.has("camp") and pages.camp.has_method("open_shop_station"):
				pages.camp.open_shop_station(tab, true))
		pages.bag.forge_requested.connect(func(st_key: String):
			_open_forge_station(st_key))
		if pages.bag.has_signal("expedition_requested"):
			pages.bag.expedition_requested.connect(func():
				_navigate("expedition"))
		if pages.bag.has_signal("camp_lobby_requested"):
			pages.bag.camp_lobby_requested.connect(func():
				_navigate("camp")
				if pages.has("camp") and pages.camp.has_method("open_drawer"):
					pages.camp.open_drawer("visitors"))
		if pages.bag.has_signal("item_codex_requested"):
			pages.bag.item_codex_requested.connect(func(item_id: String):
				open_codex_items(item_id, "bag"))
		if pages.bag.has_signal("neighbor_visit_requested"):
			pages.bag.neighbor_visit_requested.connect(_open_neighbor_from_dock)
	if pages.has("shop"):
		if pages.has("camp") and pages.camp.has_method("bind_shop_panel"):
			pages.camp.bind_shop_panel(pages.shop)
		pages.shop.shop_action_requested.connect(func(act: String, payload: String):
			action_requested.emit(act, payload))
		pages.shop.bag_requested.connect(func():
			_navigate("bag"))
		if pages.shop.has_signal("camp_requested"):
			pages.shop.camp_requested.connect(func():
				if pages.has("camp") and pages.camp.has_method("open_drawer"):
					pages.camp.open_drawer("")
				_navigate("camp"))
		pages.shop.npc_interact_requested.connect(_dispatch_npc_interact)
		pages.shop.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id, "shop"))
	if camp_dock.has_signal("storehouse_requested"):
		camp_dock.storehouse_requested.connect(_open_storehouse_from_dock)
	if camp_dock.has_signal("npc_clicked"):
		camp_dock.npc_clicked.connect(_open_neighbor_from_dock)
	if camp_dock.has_signal("npc_quick_greet_requested"):
		camp_dock.npc_quick_greet_requested.connect(_quick_greet_neighbor_from_dock)
	if camp_dock.has_signal("dock_snap_requested"):
		camp_dock.dock_snap_requested.connect(_snap_dock_to_bottom)
	if camp_dock.has_signal("weather_prayer_changed"):
		camp_dock.weather_prayer_changed.connect(func(_mode: String, _target_day: int):
			if ui_audio != null and ui_audio.has_method("play_almanac"):
				ui_audio.play_almanac("ink_brush")
			_save_settings()
			if pages.has("almanac") and is_instance_valid(pages.almanac) and not camp_dock.conditions.is_empty():
				_display_conditions(camp_dock.conditions))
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
	if expedition.has_signal("party_assign_requested"):
		expedition.party_assign_requested.connect(func(hid: String, dst_team: int, dst_slot: int):
			action_requested.emit("party_assign", "%s@%d@%d" % [hid, dst_team, dst_slot]))
	if expedition.has_signal("party_swap_teams_requested"):
		expedition.party_swap_teams_requested.connect(func():
			action_requested.emit("party_swap_teams", ""))
	expedition.sound_requested.connect(func(kind: String, vol: float):
		if ui_audio != null:
			ui_audio.play(kind, vol))
	expedition.battle_layer.visibility_changed.connect(_sync_expedition_frame)
	# 战斗结算仍可跳转到完整的旅团整备页。
	expedition.team_selection_requested.connect(func(): _open_party_management(expedition.selected_team))
	expedition.party_member_requested.connect(func(id): _open_party_management(expedition.selected_team, id))
	expedition.codex_monster_requested.connect(func(visual_id: String): open_codex_entry("monsters", visual_id, "expedition"))
	if expedition.has_signal("forge_oil_requested"):
		expedition.forge_oil_requested.connect(func(oil_id: String, team_idx: int):
			action_requested.emit("forge_apply_oil", "%s@%d" % [oil_id, team_idx]))
	if expedition.has_signal("forge_workshop_requested"):
		expedition.forge_workshop_requested.connect(func(station_key: String):
			_open_forge_station(station_key))
	if expedition.has_signal("bag_item_use_requested"):
		expedition.bag_item_use_requested.connect(func(item_id: String):
			action_requested.emit("bag_use", item_id))
	if expedition.has_signal("bag_curio_requested"):
		expedition.bag_curio_requested.connect(_open_bag_item)
	if expedition.has_signal("shop_requested"):
		expedition.shop_requested.connect(func(tab: String):
			_navigate("camp")
			if pages.has("camp") and pages.camp.has_method("open_shop_station"):
				pages.camp.open_shop_station(tab, true))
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
	if refs.roster_browser.has_signal("forge_workshop_requested"):
		refs.roster_browser.forge_workshop_requested.connect(func(member_id: String):
			_open_forge_station("inscriptions", member_id))
	if refs.roster_browser.has_signal("forge_smelt_requested"):
		refs.roster_browser.forge_smelt_requested.connect(func(mat_id: String):
			_open_forge_station("smelt", "", mat_id))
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
	talent_talisman_btn = Button.new()
	talent_talisman_btn.name = "TalentTalismanButton"
	talent_talisman_btn.text = "木符洗练"
	talent_talisman_btn.visible = false
	talent_talisman_btn.focus_mode = Control.FOCUS_NONE
	talent_talisman_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_tablet_button(talent_talisman_btn, 7.0, 2.0)
	talent_talisman_btn.add_theme_font_size_override("font_size", 11)
	talent_talisman_btn.pressed.connect(func():
		var tid := str(visual_members.get(selected_visual, ""))
		if not tid.is_empty():
			if ui_audio != null:
				ui_audio.play("seal", -14.0)
			action_requested.emit("bag_use", "reroll_talisman@" + tid))
	heading.add_child(talent_talisman_btn)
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
	var talisman_qty := 0
	for s_raw in (presentation.get("bag", {}) as Dictionary).get("slots", []):
		if s_raw is Dictionary and String(s_raw.get("kind", "")) == "item" and String(s_raw.get("id", "")) == "reroll_talisman":
			talisman_qty = int(s_raw.get("qty", 0))
			break
	var locked_exp := false
	for t_raw in (presentation.get("bag", {}) as Dictionary).get("targets", []):
		if t_raw is Dictionary and String(t_raw.get("id", "")) == talent_id:
			locked_exp = bool(t_raw.get("locked", false))
			break
	if talent_talisman_btn != null:
		talent_talisman_btn.visible = owned and talisman_qty > 0
		if talent_talisman_btn.visible:
			talent_talisman_btn.text = "木符洗练（余%d）" % talisman_qty
			talent_talisman_btn.disabled = locked_exp
			talent_talisman_btn.tooltip_text = "该成员正在远征，归营后可施符洗练" if locked_exp else "消耗随身行囊中 1 枚「洗练木符」，重塑该成员体/力/敏天赋"
	# 数值只在真的变了才重建节点，避免每次数值推送都重排一次详情列。
	var signature := JSON.stringify(talent) + str(attempt) + str(owned) + str(selected_hero) + ":" + str(talisman_qty) + ":" + str(locked_exp)
	if signature == talent_signature:
		return
	talent_signature = signature
	for child in talent_rows.get_children():
		talent_rows.remove_child(child)
		child.queue_free()
	for key in ["hp", "atk", "spd"]:
		var value := float(talent.get(key, 1.0))
		var t_col := _talent_color(value)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 5)
		row.set_meta("talent_value", value)
		row.set_meta("talent_color", t_col)
		var caption := Label.new()
		caption.text = {"hp": "体质", "atk": "力量", "spd": "敏捷"}[key]
		caption.theme_type_variation = "CaptionLabel"
		caption.add_theme_color_override("font_color", Color("665644"))
		row.add_child(caption)
		var amount := Label.new()
		amount.text = "%+.0f%%" % ((value-1.0)*100.0) if not is_equal_approx(value,1.0) else "标准"
		amount.tooltip_text = "成长倍率 ×%.2f · %s" % [value,String(tiers.get(key,""))]
		amount.mouse_filter = Control.MOUSE_FILTER_PASS
		amount.theme_type_variation = "CaptionLabel"
		amount.add_theme_color_override("font_color", t_col)
		row.add_child(amount)
		talent_rows.add_child(row)
	talent_rows.queue_redraw()
	talent_attempt.text = ""
	talent_attempt.tooltip_text = CopyCatalog.HELP["talent_rule"]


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
		UI.button_icon(lobby_header,"refresh",16)
		if pages.camp.has_method("_style_wood_plaque_button"):
			pages.camp._style_wood_plaque_button(lobby_header, false)
		else:
			UI.style_estate_button(lobby_header, 10.0, 4.0)
		lobby_header.disabled = rows.is_empty() or not bool(swap_state.get("ok", false))
		lobby_header.tooltip_text = str(swap_state.get("reason", "")) if not bool(swap_state.get("ok", false)) \
			else CopyCatalog.HELP["lobby_refresh_tip_fmt"] % _number(cost)
		if int(presentation.roster_count)>=int(presentation.roster_limit):
			lobby_header.tooltip_text += CopyCatalog.HELP["lobby_full_roster_note"]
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
	talent.add_theme_constant_override("line_spacing", 4)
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
	availability.add_theme_constant_override("line_spacing", 4)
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
		action.tooltip_text = CopyCatalog.HELP["member_joined_tip_fmt"] % str(entry.get("hero", {}).get("name", ""))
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
			if is_instance_valid(expedition) and expedition.has_method("set_ambient_audio_enabled"):
				expedition.set_ambient_audio_enabled(enabled)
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
			if enabled and ui_audio != null and ui_audio.has_method("play_settings"):
				ui_audio.play_settings("bolt_on")
			_save_settings())
	camp_dock.refresh_environment()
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
	_services().audio.set_bus_volume(AudioService.BUS_MASTER, master_volume)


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
	pages.settings.sync_switches()
	pages.settings.show_volume(100)
	pages.settings.show_fps(60)
	window_mode.set_scale(0.0)
	window_mode.set_dock_pinned(true)
	window_mode.set_pinned(management_window, false)
	camp_dock.set_thunder_enabled(true)
	camp_dock.set_ambient_audio_enabled(true)
	if is_instance_valid(expedition) and expedition.has_method("set_ambient_audio_enabled"):
		expedition.set_ambient_audio_enabled(true)
	if ui_audio != null and ui_audio.has_method("set_enabled"):
		ui_audio.set_enabled(true)
	_apply_master_volume()
	_apply_fps_cap()
	_sync_portrait_playback()
	pages.settings.sync_display_preview(1.0, false, false, true)
	window_mode.reset_layout()
	_save_settings()
	if ui_audio != null and ui_audio.has_method("play_settings"):
		ui_audio.play_settings("chime")
	show_message(CopyCatalog.HELP["default_prefs_restored"])

func _record_climate_chronicle() -> void:
	if camp_dock == null or camp_dock.conditions.is_empty():
		return
	var ph_list: Array = climate_chronicle.get("phenomena", [])
	var term_list: Array = climate_chronicle.get("terms", [])
	var occ_list: Array = climate_chronicle.get("occasions", [])
	var spell_list: Array = climate_chronicle.get("spells", [])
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
	var spell_id := String(camp_dock.conditions.get("spell_id", ""))
	if not spell_id.is_empty() and not spell_list.has(spell_id):
		spell_list.append(spell_id)
	climate_chronicle["phenomena"] = ph_list
	climate_chronicle["terms"] = term_list
	climate_chronicle["occasions"] = occ_list
	climate_chronicle["spells"] = spell_list
	if codex_page != null and codex_page.has_method("set_climate_chronicle"):
		codex_page.set_climate_chronicle(climate_chronicle)


func _sync_camp_page_environment() -> void:
	_record_climate_chronicle()
	var env := PageContract.make_environment(camp_dock, presentation)
	if not env.is_empty():
		_services().pages.broadcast_environment(env)
	_check_seasonal_arrival_slips()


func _mount_seasonal_slips() -> void:
	if seasonal_slip_mgmt == null and refs.has("management_surface"):
		seasonal_slip_mgmt = SeasonalSlipToast.new()
		seasonal_slip_mgmt.compact_mode = false
		seasonal_slip_mgmt.almanac_requested.connect(_navigate.bind("almanac"))
		refs.management_surface.add_child(seasonal_slip_mgmt)
	if seasonal_slip_dock == null and is_instance_valid(camp_dock):
		seasonal_slip_dock = SeasonalSlipToast.new()
		seasonal_slip_dock.compact_mode = true
		seasonal_slip_dock.almanac_requested.connect(_navigate.bind("almanac"))
		camp_dock.add_child(seasonal_slip_dock)


func show_seasonal_slip(title: String, subtitle: String, stamp_tex: Texture2D, accent := Color("9c3e2e"), duration := 4.6) -> void:
	_services().notifications.post_slip(title, subtitle, stamp_tex, accent, duration, "", 0)


func _present_seasonal_slip(title: String, subtitle: String, stamp_tex: Texture2D, accent := Color("9c3e2e"), duration := 4.6) -> void:
	_mount_seasonal_slips()
	var use_mgmt := is_instance_valid(management_window) and management_window.visible and seasonal_slip_mgmt != null
	if use_mgmt:
		if seasonal_slip_dock != null:
			seasonal_slip_dock.dismiss(false)
		seasonal_slip_mgmt.set_daylight(camp_dock.daylight if is_instance_valid(camp_dock) else Vector3.ZERO)
		seasonal_slip_mgmt.present_slip(title, subtitle, stamp_tex, accent, duration)
		var host_sz: Vector2 = refs.management_surface.size
		if host_sz.x > 100.0 and host_sz.y > 100.0:
			seasonal_slip_mgmt.position = Vector2(
				roundf(host_sz.x - seasonal_slip_mgmt.size.x - 24.0),
				22.0
			)
	elif seasonal_slip_dock != null and is_instance_valid(camp_dock):
		if seasonal_slip_mgmt != null:
			seasonal_slip_mgmt.dismiss(false)
		seasonal_slip_dock.set_daylight(camp_dock.daylight)
		seasonal_slip_dock.present_slip(title, subtitle, stamp_tex, accent, duration)
		var d_sz: Vector2 = camp_dock.size
		var sx := roundf(clampf(d_sz.x - seasonal_slip_dock.size.x - 16.0, 12.0, maxf(12.0, d_sz.x - seasonal_slip_dock.size.x - 12.0)))
		var sy := 32.0
		seasonal_slip_dock.position = Vector2(sx, sy)
	if ui_audio != null and ui_audio.has_method("play_almanac"):
		ui_audio.play_almanac("ink_brush")


func _check_seasonal_arrival_slips() -> void:
	if not is_instance_valid(camp_dock) or camp_dock.conditions.is_empty():
		return
	var cond: Dictionary = camp_dock.conditions
	var day_num := int(cond.get("day", 1))
	var occ_id := String(cond.get("occasion_id", ""))
	var term_name := String(cond.get("solar_term_name", ""))
	var active_ids: Array = camp_dock.phenomena.get("active_ids", [])
	var dev_preview: bool = (pages.has("settings") and bool(pages.settings.get("advanced_open"))) or camp_dock.preview_minute >= 0
	if not _seasonal_slip_primed or dev_preview:
		_seasonal_slip_primed = true
		_last_slip_day = day_num
		_last_slip_occ = occ_id
		_last_slip_term = term_name
		_last_slip_spell = String(cond.get("spell_id", ""))
		for pid in active_ids:
			_seen_phenom_slips["%d:%s" % [day_num, String(pid)]] = true
		return
	if day_num != _last_slip_day:
		_last_slip_day = day_num
		_seen_phenom_slips.clear()

	# Priority 1: Festival / Special Event natural arrival
	if not occ_id.is_empty() and occ_id != _last_slip_occ:
		_last_slip_occ = occ_id
		_last_slip_term = term_name
		var occ_name := String(cond.get("occasion_name", ""))
		var fest_d: Dictionary = cond.get("festival", {})
		var ev_d: Dictionary = cond.get("special_event", {})
		var occ_col := Color(String(fest_d.get("color", ev_d.get("color", "9c3e2e"))))
		var bl_title := String(camp_dock.climate_blessing.get("title", ""))
		var bl_short := String(camp_dock.climate_blessing.get("short", ""))
		var slip_title := ("%s · %s" % [occ_name, bl_title]) if not bl_title.is_empty() else occ_name
		var slip_sub := bl_short if not bl_short.is_empty() else String(fest_d.get("desc", ev_d.get("desc", "")))
		show_seasonal_slip(slip_title, slip_sub, AlmanacArt.occasion_stamp_texture(occ_id, true), occ_col, 4.8)
		return
	if occ_id.is_empty():
		_last_slip_occ = ""

	# Priority 2: Major Solar Term first day (立春/春分/立夏/夏至/立秋/秋分/立冬/冬至)
	if bool(cond.get("solar_term_major", false)) and int(cond.get("solar_term_day", 0)) == 1 and term_name != _last_slip_term and not term_name.is_empty():
		_last_slip_term = term_name
		var s_idx := clampi(int(cond.get("season", 0)), 0, 3)
		var season_accents: Array[Color] = [Color("9e4d5e"), Color("43684a"), Color("a05030"), Color("3d6278")]
		var t_hint := String(cond.get("solar_term_hint", ""))
		var t_phen := String(cond.get("solar_term_phenology", ""))
		var t_custom := String(cond.get("solar_term_custom", ""))
		var slip_title := "%s · %s" % [term_name, t_hint]
		var slip_sub := ("%s · %s" % [t_phen, t_custom]) if not t_custom.is_empty() else t_phen
		show_seasonal_slip(slip_title, slip_sub, AlmanacArt.solar_term_stamp_texture(s_idx), season_accents[s_idx], 4.6)
		return
	_last_slip_term = term_name

	# Priority 2b: Multi-Day Synoptic Weather Spell Day-1 natural arrival
	var spell_id := String(cond.get("spell_id", ""))
	if not spell_id.is_empty() and int(cond.get("spell_day", 0)) == 1 and spell_id != _last_slip_spell:
		_last_slip_spell = spell_id
		var spell_d: Dictionary = cond.get("synoptic_spell", {})
		var s_idx := clampi(int(cond.get("season", 0)), 0, 3)
		var sp_name := String(cond.get("spell_name", ""))
		var sp_dur := int(cond.get("spell_duration", 3))
		var sp_phase := String(cond.get("spell_phase", ""))
		var sp_bl: Dictionary = spell_d.get("blessing", {})
		var sp_short := String(sp_bl.get("short", ""))
		var sp_col := Color(String(spell_d.get("color", "5c7a8a")))
		var slip_title := "%s · 连日 %d 天" % [sp_name, sp_dur]
		var slip_sub := ("%s · %s" % [sp_phase, sp_short]) if not sp_short.is_empty() else String(spell_d.get("desc", sp_phase))
		show_seasonal_slip(slip_title, slip_sub, AlmanacArt.spell_stamp_texture(spell_id, true), sp_col, 4.6)
		return
	if spell_id.is_empty():
		_last_slip_spell = ""

	# Priority 3: Rare visual phenomenon first arrival on this day
	const RARE_PHENOMS := ["blood_moon", "rainbow", "meteors", "first_snow", "sunshower", "fireflies"]
	for pid: String in RARE_PHENOMS:
		if active_ids.has(pid):
			var dedup_key := "%d:%s" % [day_num, pid]
			if not _seen_phenom_slips.has(dedup_key):
				_seen_phenom_slips[dedup_key] = true
				var p_name := ""
				var p_hint := ""
				for spec: Dictionary in camp_dock.Calendar.PHENOMENA_CATALOG:
					if String(spec.id) == pid:
						p_name = String(spec.name)
						p_hint = String(spec.hint)
						break
				if not p_name.is_empty():
					var p_col := Color("9c3e2e") if pid == "blood_moon" else (Color("43684a") if pid == "fireflies" else Color("3d6278"))
					show_seasonal_slip("%s · 天象奇观" % p_name, p_hint, AlmanacArt.phenomenon_stamp_texture(pid, true), p_col, 4.4)
					return

func _display_conditions(state: Dictionary) -> void:
	pages.settings.show_conditions(state, camp_dock.calendar.season_override, camp_dock.calendar.weather_override)
	if pages.settings.has_method("show_occasion"):
		pages.settings.show_occasion(camp_dock.calendar.festival_override, camp_dock.calendar.event_override)
	_sync_camp_page_environment()
	var npc_env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers) else {}
	if is_instance_valid(camp_dock):
		npc_env["minute"] = float(camp_dock.current_minute)
	if pages.has("roster") and pages.roster.has_method("set_environment"):
		pages.roster.set_environment(
			camp_dock.daylight,
			int(camp_dock.conditions.get("season", 0)),
			int(presentation.get("camp", {}).get("level", 1)),
			float(camp_dock.conditions.get("moon_phase", 0.5)),
			camp_dock.weather.rates.x,
			camp_dock.weather.rates.y,
			camp_dock.wind
		)
		if pages.roster.has_method("set_npc_environment"):
			pages.roster.set_npc_environment(camp_dock.daylight, npc_env)
	if pages.has("pvp") and pages.pvp.has_method("set_npc_environment"):
		pages.pvp.set_npc_environment(camp_dock.daylight, npc_env)
	if achievement_page != null and achievement_page.has_method("set_environment"):
		achievement_page.set_environment(camp_dock.daylight)
		if achievement_page.has_method("set_npc_environment"):
			achievement_page.set_npc_environment(camp_dock.daylight, npc_env)
	if codex_page != null and codex_page.has_method("set_environment"):
		codex_page.set_environment(camp_dock.daylight)
	if pages.has("bag") and pages.bag.has_method("set_live_weather"):
		var w_cat := _live_weather_category()
		var w_title := String(state.get("weather_name", state.get("weather_label", "晴朗")))
		pages.bag.set_live_weather(w_cat, w_title)
	if active_page == "almanac" and management_window.visible:
		_refresh_almanac()


func _dispatch_npc_interact(npc_id: String, verb: String) -> void:
	if verb.begins_with("bag_gift:"):
		var gid := verb.substr(9)
		if not gid.is_empty():
			action_requested.emit("bag_use", "%s@%s" % [gid, npc_id])
		return
	action_requested.emit("npc_interact", "%s@%s" % [npc_id, verb])


func _open_bag_item(item_id: String) -> void:
	_navigate("bag")
	if pages.has("bag") and pages.bag.has_method("select_item_by_id"):
		pages.bag.select_item_by_id(item_id)


func _live_weather_category() -> String:
	if is_instance_valid(camp_dock) and camp_dock.conditions is Dictionary:
		var raw_w: Variant = camp_dock.conditions.get("weather", camp_dock.conditions.get("weather_id", "sunny"))
		var wid := ""
		if raw_w is Dictionary:
			wid = str((raw_w as Dictionary).get("id", (raw_w as Dictionary).get("kind", "sunny"))).to_lower()
		else:
			wid = str(raw_w).to_lower()
		if wid.contains("rain") or wid.contains("storm") or wid.contains("drizzle") or wid.contains("typhoon") or wid.contains("shower"):
			return "rain"
		if wid.contains("snow") or wid.contains("fog") or wid.contains("frost") or wid.contains("mist") or wid.contains("sleet") or wid.contains("cold"):
			return "snow"
		if camp_dock.weather != null:
			if float(camp_dock.weather.rates.x) > 0.05:
				return "rain"
			if float(camp_dock.weather.rates.y) > 0.05:
				return "snow"
	return "sunny"

func _display_camp_time(minute: int) -> void:
	refs.camp_time.set_value_no_signal(minute)
	refs.camp_time_label.text = "%02d:%02d" % [minute / 60, minute % 60]
	pages.settings.show_time(refs.camp_time_label.text, camp_dock.temperature)
	pages.settings.show_atmosphere(camp_dock.calendar.overrides, camp_dock.wind, camp_dock.weather.target_rates, camp_dock.temperature)
	_sync_camp_page_environment()
	var npc_env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers) else {}
	npc_env["minute"] = float(minute)
	if pages.has("roster") and pages.roster.has_method("set_environment"):
		pages.roster.set_environment(
			camp_dock.daylight,
			int(camp_dock.conditions.get("season", 0)),
			int(presentation.get("camp", {}).get("level", 1)),
			float(camp_dock.conditions.get("moon_phase", 0.5)),
			camp_dock.weather.rates.x,
			camp_dock.weather.rates.y,
			camp_dock.wind
		)
		if pages.roster.has_method("set_npc_environment"):
			pages.roster.set_npc_environment(camp_dock.daylight, npc_env)
	if pages.has("pvp") and pages.pvp.has_method("set_npc_environment"):
		pages.pvp.set_npc_environment(camp_dock.daylight, npc_env)
	if achievement_page != null and achievement_page.has_method("set_environment"):
		achievement_page.set_environment(camp_dock.daylight)
		if achievement_page.has_method("set_npc_environment"):
			achievement_page.set_npc_environment(camp_dock.daylight, npc_env)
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
	achievement_page.claim_requested.connect(func(id: String):
		action_requested.emit("claim_achievement", id))
	if achievement_page.has_signal("npc_interact_requested"):
		achievement_page.npc_interact_requested.connect(_dispatch_npc_interact)
	if achievement_page.has_signal("npc_codex_requested"):
		achievement_page.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id, "achievements"))
	if achievement_page.has_signal("npc_veranda_requested"):
		achievement_page.npc_veranda_requested.connect(_open_neighbor_from_dock)

func _refresh_achievements() -> void:
	var data: Dictionary = presentation.get("achievements", {})
	achievement_page.render(data)
	var pending := int(data.get("pending_count", 0))
	achievement_dot.visible = pending > 0
	var hint := " · %d 项奖励待领取" % pending if pending > 0 else ""
	achievement_entry.tooltip_text = "功绩阁 · %d/%d%s（6）" % [int(data.get("unlocked", 0)), int(data.get("total", 0)), hint]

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
	if codex_page.has_signal("expedition_stage_requested"):
		codex_page.expedition_stage_requested.connect(func(stage_id: String):
			_navigate("expedition")
			if expedition != null and not expedition.battle_running and not stage_id.is_empty():
				expedition.stage_location_requested.emit(stage_id))
	if codex_page.has_signal("bag_requested"):
		codex_page.bag_requested.connect(func(_item_id: String):
			if pages.has("bag"):
				_navigate("bag"))
	if codex_page.has_signal("shop_requested"):
		codex_page.shop_requested.connect(func(tab: String):
			if pages.has("camp") and pages.camp.has_method("open_shop_station"):
				_navigate("camp")
				pages.camp.open_shop_station(tab, true))
	if codex_page.has_signal("forge_requested"):
		codex_page.forge_requested.connect(func(st_key: String):
			if pages.has("forge"):
				_open_forge_station(st_key))
	if codex_page.has_signal("expedition_requested"):
		codex_page.expedition_requested.connect(func():
			_navigate("expedition"))
	if codex_page.has_signal("almanac_requested"):
		codex_page.almanac_requested.connect(func():
			_navigate("almanac"))
	if codex_page.has_method("set_item_jumps"):
		codex_page.set_item_jumps({
			"bag": pages.has("bag"),
			"shop": pages.has("shop"),
			"forge": pages.has("forge"),
			"expedition": true,
		})
	if pages.has("almanac") and pages.almanac.has_signal("codex_chronicle_requested"):
		pages.almanac.codex_chronicle_requested.connect(func(sub_filter: String):
			open_codex_almanac(sub_filter, "almanac"))

func _build_roster_lore_link() -> void:
	if refs.roster_browser == null:
		return
	roster_lore_button = Button.new()
	roster_lore_button.name = "OpenHumanCodex"
	roster_lore_button.tooltip_text = CopyCatalog.HELP["codex_lore_link_tip"]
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


func open_codex_items(item_id := "", return_page := "") -> void:
	if modal != null and modal.visible:
		return
	_navigate("codex")
	if codex_page != null and codex_page.has_method("open_item_codex"):
		codex_page.open_item_codex(item_id, return_page)

func _refresh_codex() -> void:
	if codex_page == null:
		return
	if codex_page.has_method("set_climate_chronicle"):
		codex_page.set_climate_chronicle(climate_chronicle)
	if camp_dock != null:
		if codex_page.has_method("set_current_climate"):
			codex_page.set_current_climate(camp_dock.conditions, camp_dock.phenomena.get("active_ids", []))
		elif codex_page.has_method("set_current_solar_term"):
			codex_page.set_current_solar_term(String(camp_dock.conditions.get("solar_term_name", "")))
	codex_page.render(presentation)
	var data: Dictionary = presentation.get("codex", {})
	var unread := int(data.get("unread_count", 0))
	codex_dot.visible = unread > 0
	var tail := " · %d 条新收录" % unread if unread > 0 else ""
	codex_entry.tooltip_text = "异闻图鉴 · 魔物 %d/%d · 人物 %d/%d%s（8）" % [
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
	GameWindowShell.set_compact(self, enabled)

func _sync_dock_mode() -> void:
	GameWindowShell.sync_dock_mode(self)

func _set_concealed(enabled: bool) -> void:
	GameWindowShell.set_concealed(self, enabled)

func _sync_window_shape() -> void:
	GameWindowShell.sync_window_shape(self)

func _focus_dock() -> void:
	GameWindowShell.focus_dock(self)

func _update_floating() -> void:
	GameWindowShell.update_floating(self)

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

func _open_forge_station(station_key: String, focus_member := "", target_mat := "") -> void:
	if not pages.has("forge") or modal.visible:
		return
	_navigate("forge")
	if pages.forge.has_method("open_station"):
		pages.forge.open_station(station_key, focus_member, target_mat)


func _toggle_navigate(key: String) -> void:
	if not pages.has(key) or modal.visible:
		return
	if management_window.visible and active_page == key:
		if key == "camp" and not pages.camp.active_drawer.is_empty():
			pages.camp.open_drawer("")
			return
		if key == "forge" and pages.forge.has_method("is_drawer_open") and pages.forge.is_drawer_open():
			pages.forge.handle_escape()
			return
		if key == "shop" and pages.has("shop") and pages.shop.has_method("is_drawer_open") and pages.shop.is_drawer_open():
			pages.shop.handle_escape()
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

func _open_forge_from_dock() -> void:
	if modal.visible:
		return
	var browser = refs.get("roster_browser")
	var already_in_forge: bool = management_window.visible and active_page == "roster" and is_instance_valid(browser) and browser.is_drawer_open() and browser.journal_tabs.current_tab == 1
	if already_in_forge:
		_return_to_camp()
		return
	# Ensure an owned member is selected before jumping into the Equipment ("兵装") tab.
	var cur_mid := str(visual_members.get(selected_visual, ""))
	var cur_owned := bool(presentation.get("members", {}).get(cur_mid, {}).get("owned", false))
	if not cur_owned:
		for visual_id in roster_cards:
			var mid := str(visual_members.get(visual_id, ""))
			if not mid.is_empty() and bool(presentation.get("members", {}).get(mid, {}).get("owned", false)):
				selected_visual = str(visual_id)
				selected_hero = mid
				break
	_roster_drawer_pinned = true
	_navigate("roster")
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.focus_visual(selected_visual, false)
	if is_instance_valid(browser):
		browser.set_drawer_open(true, false)
		if browser.has_method("set_growth_tab_silent"):
			browser.set_growth_tab_silent(1)
		elif browser.journal_tabs != null and browser.journal_tabs.get_tab_count() > 1 and not browser.journal_tabs.is_tab_disabled(1):
			browser.journal_tabs.current_tab = 1
	if is_instance_valid(camp_dock) and camp_dock.has_method("set_active_page"):
		camp_dock.set_active_page("forge")

func _snap_dock_to_bottom() -> void:
	if modal != null and modal.visible:
		return
	if not window_mode.dock_anchored:
		window_mode.snap_dock_to_bottom()
		if ui_audio != null:
			ui_audio.play("wood", -18.0)

func _quick_greet_neighbor_from_dock(npc_id: String) -> void:
	if npc_id.is_empty():
		return
	action_requested.emit("npc_interact", "%s@greet" % npc_id)


func _open_neighbor_from_dock(npc_id: String) -> void:
	if modal != null and modal.visible:
		return
	var env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers) else {}
	var s_idx := int(camp_dock.conditions.get("season", 0)) if is_instance_valid(camp_dock) else 0
	if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers):
		var CampNpcs := preload("res://scripts/models/camp_npcs.gd")
		var greet := CampNpcs.contextual_line(npc_id, env, "greet", 0)
		camp_dock.villagers.show_speech_bubble(npc_id, greet, false)
	if pages.camp.neighbors_panel != null:
		pages.camp.neighbors_panel.set_environment(camp_dock.daylight, env, s_idx)
	if not management_window.visible or active_page != "camp":
		_navigate("camp")
	pages.camp.open_neighbor(npc_id)

func show_npc_interaction_result(result: Dictionary) -> void:
	var env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers) else {}
	var s_idx := int(camp_dock.conditions.get("season", 0)) if is_instance_valid(camp_dock) else 0
	if pages.has("camp") and pages.camp.neighbors_panel != null:
		pages.camp.neighbors_panel.set_environment(camp_dock.daylight, env, s_idx)
		pages.camp.apply_npc_feedback(result)
	if pages.has("forge") and pages.forge.has_method("show_npc_result"):
		pages.forge.show_npc_result(result)
	if pages.has("shop") and pages.shop.has_method("apply_npc_feedback"):
		pages.shop.apply_npc_feedback(result)
	if pages.has("roster") and pages.roster.has_method("apply_npc_feedback"):
		pages.roster.apply_npc_feedback(result)
	if pages.has("pvp") and pages.pvp.has_method("apply_npc_feedback"):
		pages.pvp.apply_npc_feedback(result)
	if achievement_page != null and achievement_page.has_method("apply_npc_feedback"):
		achievement_page.apply_npc_feedback(result)
	if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers):
		var verb := String(result.get("verb", "greet"))
		if verb == "tea_party":
			var guests: Array = result.get("guests", [])
			if not guests.is_empty():
				camp_dock.villagers.show_speech_bubble(String(guests[0]), "茶亭围炉共饮，好香！", true)
			return
		var npc_id := String(result.get("npc_id", ""))
		var CampNpcs := preload("res://scripts/models/camp_npcs.gd")
		var line := CampNpcs.feedback_line(result, env)
		camp_dock.villagers.show_speech_bubble(npc_id, line, verb in ["gift", "wish_gift", "favor", "moment"] or bool(result.get("leveled_up", false)) or bool(result.get("play_great", false)))

func _navigate(key: String) -> void:
	if key == "shop" and pages.has("camp") and pages.camp.has_method("open_drawer"):
		if modal.visible:
			return
		_navigate("camp")
		pages.camp.open_drawer("shop", true)
		return
	if not pages.has(key) or modal.visible:
		return
	if window_mode.concealed:
		_set_concealed(false)
	var prev_page := active_page
	var page_changed := active_page != key or not management_window.visible
	active_page = key
	if page_changed:
		_services().bus.emit_page_navigated(prev_page, key)
	if key == "expedition":
		_expedition_settled = false
	_sync_dock_expedition()
	management_window.title = Glossary.window_title(key)
	_apply_page_chrome(key, key == "expedition" and expedition.battle_running)
	window_mode.set_management_layout("map" if key == "expedition" else "panel")
	refs.home.set_pressed_no_signal(key not in ["expedition", "codex"])
	var dock_key := "camp" if key == "shop" else key
	for id in pages:
		if id == "shop" and pages.has("camp") and pages.camp.shop_panel == pages[id]:
			continue
		pages[id].visible = id == key
		if nav.has(id):
			nav[id].set_pressed_no_signal(id == dock_key)
	if camp_dock != null and camp_dock.has_method("set_active_page"):
		camp_dock.set_active_page(dock_key)
	if key != "roster":
		_roster_drawer_pinned = false
	if key == "roster" and page_changed and not _roster_drawer_pinned and refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(false, false)
	_refresh()
	if key == "almanac" and page_changed:
		pages.almanac.show_today(false)
	_adapt_layout()
	window_mode.open_management(get_window(), management_window)
	_apply_fps_cap()
	if page_changed:
		if key == "codex" and codex_page != null and codex_page.has_method("play_book_open"):
			codex_page.play_book_open()
		elif key == "settings" and pages.has("settings") and pages.settings.has_method("play_book_open"):
			pages.settings.play_book_open()
		elif key == "almanac" and pages.has("almanac") and pages.almanac.has_method("play_book_open"):
			pages.almanac.play_book_open()
		elif ui_audio != null:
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
		if camp_dock != null:
			achievement_page.set_environment(camp_dock.daylight)
			var npc_env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock.villagers) else {}
			npc_env["minute"] = float(camp_dock.current_minute)
			achievement_page.set_npc_environment(camp_dock.daylight, npc_env)
		achievement_page.focus_default_card(true)
	if key == "expedition" and expedition.battle_layer.settle_panel.is_visible_in_tree() and not expedition.battle_layer.settle_map_button.disabled:
		expedition.battle_layer.settle_map_button.grab_focus()

func _on_hall_character_clicked(visual_id: String) -> void:
	if visual_id == selected_visual and refs.has("roster_browser") and refs.roster_browser.has_method("is_drawer_open") and refs.roster_browser.is_drawer_open():
		_roster_drawer_pinned = false
		refs.roster_browser.set_drawer_open(false, true)
		if ui_audio != null:
			ui_audio.play_residence("drawer_close")
		return
	if ui_audio != null:
		var was_open: bool = refs.has("roster_browser") and refs.roster_browser.has_method("is_drawer_open") and refs.roster_browser.is_drawer_open()
		ui_audio.play_residence("focus_tick" if was_open else "drawer_open")
	_select_visual(visual_id, true)


func _on_hall_empty_clicked() -> void:
	if refs.has("roster_browser") and refs.roster_browser.is_drawer_open():
		_roster_drawer_pinned = false
		refs.roster_browser.set_drawer_open(false, true)
		if ui_audio != null:
			ui_audio.play_residence("drawer_close")


func _select_hero(id: String, animate_drawer := false) -> void:
	selected_hero = id
	for visual_id in visual_members:
		if visual_members[visual_id] == id:
			selected_visual = visual_id
	_roster_drawer_pinned = true
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.selected_visual = selected_visual
	_refresh()
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.focus_visual(selected_visual, animate_drawer)
	if refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(true, animate_drawer)


func _select_visual(id: String, animate_drawer := false) -> void:
	selected_visual = id
	if visual_members.has(id):
		selected_hero = str(visual_members[id])
	_roster_drawer_pinned = true
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.selected_visual = selected_visual
	_refresh()
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.focus_visual(selected_visual, animate_drawer)
	if refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(true, animate_drawer)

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
	if is_instance_valid(camp_dock):
		var upg_ready := bool(presentation.camp.action.get("available", false))
		var wish_ready := not Array(presentation.get("camp_npcs", {}).get("wish_ids", [])).is_empty()
		var ach_ready := int(presentation.get("achievements", {}).get("pending_count", 0)) > 0
		if camp_dock.has_method("set_facility_attentions"):
			camp_dock.set_facility_attentions(upg_ready, wish_ready, ach_ready)
		elif camp_dock.has_method("set_camp_upgrade_ready"):
			camp_dock.set_camp_upgrade_ready(upg_ready)
	if pages.camp.has_method("set_offline_reward"):
		pages.camp.set_offline_reward(offline_reward)
	pages.camp.present(presentation)
	pages.camp.update_progress(camp_progress)
	if pages.has("forge") and pages.forge.has_method("render"):
		pages.forge.render(presentation)
		if camp_dock != null and pages.forge.has_method("set_environment"):
			pages.forge.set_environment(camp_dock.daylight, int(camp_dock.conditions.get("season", 0)), float(camp_dock.conditions.get("moon_phase", 0.5)))
	if pages.has("bag") and pages.bag.has_method("render"):
		pages.bag.render(presentation)
	if pages.has("shop") and pages.shop.has_method("render"):
		if not (pages.has("camp") and pages.camp.shop_panel == pages.shop):
			pages.shop.render(presentation)
		if camp_dock != null and pages.shop.has_method("set_environment"):
			pages.shop.set_environment(camp_dock.daylight, int(camp_dock.conditions.get("season", 0)), float(camp_dock.conditions.get("moon_phase", 0.5)))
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
	if pages.has("pvp") and pages.pvp.has_method("present_npcs"):
		pages.pvp.present_npcs(presentation)
	if pages.has("roster") and pages.roster.has_method("present_npcs"):
		pages.roster.present_npcs(presentation)
	if achievement_page != null and achievement_page.has_method("present_npcs"):
		achievement_page.present_npcs(presentation)
	var names: Array[String] = []
	for id in presentation.party:
		var hero: Dictionary = presentation.members[id].hero
		names.append(str(hero.name))
	if names.is_empty():
		refs.pvp_party.text = CopyCatalog.HELP["party_empty_status_fmt"] % presentation.party_limit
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
	RosterPagePresenter.refresh_roster(self)

func _keep_selection_visible() -> void:
	RosterPagePresenter.keep_selection_visible(self)

func _refresh_details() -> void:
	RosterPagePresenter.refresh_details(self)

func _refresh_equipment() -> void:
	RosterPagePresenter.refresh_equipment(self)

func _forge_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	if refs.has("roster_browser") and refs.roster_browser.portrait_view.stage.visible and refs.roster_browser.portrait_view.has_method("celebrate_action"):
		refs.roster_browser.portrait_view.celebrate_action()
	action_requested.emit("forge", str(visual_members[selected_visual]))

func _bind_availability(button: Button, reason: Control, result: Dictionary) -> void:
	RosterPagePresenter.bind_availability(button, reason, result)

func _upgrade_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	if refs.has("roster_browser") and refs.roster_browser.portrait_view.stage.visible and refs.roster_browser.portrait_view.has_method("celebrate_action"):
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
	GameModalController.show_modal(self, title, body, accept, callback, cancel, receipt)

func _close_modal() -> void:
	GameModalController.close_modal(self)

func _accept_modal() -> void:
	GameModalController.accept_modal(self)

func _show_menu() -> void:
	GameModalController.show_menu(self)

func _show_help() -> void:
	GameModalController.show_help(self)

func show_offline() -> void:
	GameModalController.show_offline(self)

func _confirm_new_game() -> void:
	GameModalController.confirm_reset(self)

func _confirm_reset() -> void:
	GameModalController.confirm_reset(self)

func _format_backup_hint() -> String:
	return GameModalController.format_backup_hint(self)

func _refresh_archive_meta() -> void:
	GameModalController.refresh_archive_meta(self)

func _prompt_export_save() -> void:
	GameModalController.prompt_export_save(self)

func _prompt_import_save() -> void:
	GameModalController.prompt_import_save(self)

func _confirm_restore() -> void:
	GameModalController.confirm_restore(self)


func prepare_session_reset() -> void:
	_services().pages.reset_all_sessions()


func reset_session() -> void:
	expedition.reset_preparation()
	floating_status.clear_activity()
	if pages.has("camp") and pages.camp.has_method("open_drawer"):
		pages.camp.open_drawer("")
	if achievement_page != null and achievement_page.has_method("handle_escape"):
		achievement_page.handle_escape()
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
	_services().notifications.notify(value, &"", "", 0)


func _present_toast_notice(value: String, _level: StringName = &"info") -> void:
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
	if pages.has("settings") and pages.settings.has_method("show_save_status"):
		pages.settings.show_save_status(status, save_failed or testing)
	else:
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
	if is_instance_valid(expedition) and expedition.has_method("set_ambient_audio_enabled"):
		expedition.set_ambient_audio_enabled(amb_on)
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
	pages.settings.sync_switches()
	pages.settings.show_volume(master_volume)
	_services().audio.apply_preferences({
		"master_volume": master_volume,
		"ui_volume": int(values.get("ui_volume", 100)),
		"sfx_volume": int(values.get("sfx_volume", 100)),
		"ambient_volume": int(values.get("ambient_volume", 100)),
		"bgm_volume": int(values.get("bgm_volume", 100)),
		"ui_sfx_enabled": ui_sfx_enabled,
		"ambient_audio_enabled": amb_on,
		"thunder_enabled": refs.thunder.button_pressed,
	})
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
	_services().pages.broadcast_motion(enabled)

func get_preferences() -> Dictionary:
	var amb_enabled: bool = refs.ambient_audio.button_pressed if refs.has("ambient_audio") else camp_dock.ambient_audio_enabled
	var audio_prefs := _services().audio.export_preferences()
	return {
		"pinned": refs.pinned.button_pressed,
		"dock_pinned": refs.dock_pinned.button_pressed if refs.has("dock_pinned") else true,
		"thunder_enabled": refs.thunder.button_pressed,
		"ambient_audio_enabled": amb_enabled,
		"reduce_motion": refs.motion.button_pressed,
		"dock_scale": window_mode.ui_scale,
		"fps_cap": fps_cap,
		"master_volume": master_volume,
		"ui_volume": int(audio_prefs.get("ui_volume", 100)),
		"sfx_volume": int(audio_prefs.get("sfx_volume", 100)),
		"ambient_volume": int(audio_prefs.get("ambient_volume", 100)),
		"bgm_volume": int(audio_prefs.get("bgm_volume", 100)),
		"ui_sfx_enabled": ui_sfx_enabled,
		"camp_clock_offset": camp_dock.clock_offset_seconds,
		"climate_chronicle": climate_chronicle.duplicate(true),
		"camp_environment": {"calendar_version": 2, "origin": camp_dock.calendar.origin, "developer": pages.settings.advanced_open,
			"season": camp_dock.calendar.season_override, "weather": camp_dock.calendar.weather_override,
			"overrides": camp_dock.calendar.overrides.duplicate(),
			"weather_prayer": camp_dock.calendar.weather_prayer_state(),
			"leaf_piles": camp_dock.scenery.get_node("FallingLeaves").snapshot(camp_dock.conditions.day),
			"transition": camp_dock.weather.snapshot(camp_dock.conditions.day)}}

var _chrome_frames: Dictionary = {}
var _empty_chrome_box := StyleBoxEmpty.new()

func _apply_page_chrome(key: String, in_battle := false) -> void:
	GameWindowShell.apply_page_chrome(self, key, in_battle)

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
	return _services().input.dispatch_back(allow_close_window)


func _handle_page_shortcuts(event: InputEventKey, viewport: Viewport) -> bool:
	if not management_window.visible:
		return false
	var focus_owner := viewport.gui_get_focus_owner()
	var kc := event.keycode
	if active_page == "roster" and pages.has("roster") and pages.roster.hall_stage != null and not refs.enemy_gallery.visible:
		var hall = pages.roster.hall_stage
		var browser = refs.get("roster_browser")
		var drawer_was_open: bool = is_instance_valid(browser) and browser.has_method("is_drawer_open") and bool(browser.is_drawer_open())
		if kc == KEY_UP or kc == KEY_W:
			if hall.current_floor < hall.floor_count() - 1:
				hall.go_to_floor(hall.current_floor + 1, true)
				return true
			if hall.floor_count() > 1 and ui_audio != null:
				ui_audio.play_residence("locked_thud")
				return true
		elif kc == KEY_DOWN or kc == KEY_S:
			if hall.current_floor > 0:
				hall.go_to_floor(hall.current_floor - 1, true)
				return true
			if hall.floor_count() > 1 and ui_audio != null:
				ui_audio.play_residence("locked_thud")
				return true
		elif kc == KEY_LEFT or kc == KEY_A or kc == KEY_RIGHT or kc == KEY_D:
			var vids: Array[String] = hall.ordered_floor_visuals()
			if not vids.is_empty():
				var step := -1 if (kc == KEY_LEFT or kc == KEY_A) else 1
				var target_idx := 0
				if not drawer_was_open:
					target_idx = 0 if step > 0 else vids.size() - 1
				else:
					var cur_idx := vids.find(selected_visual)
					target_idx = (0 if step > 0 else vids.size() - 1) if cur_idx < 0 else posmod(cur_idx + step, vids.size())
				var target_vid: String = vids[target_idx]
				if drawer_was_open and target_vid == selected_visual:
					if ui_audio != null:
						ui_audio.play_residence("locked_thud")
				else:
					hall.play_reaction(target_vid)
					if ui_audio != null:
						ui_audio.play_residence("focus_tick" if drawer_was_open else "drawer_open")
					_select_visual(target_vid, true)
				return true
			if ui_audio != null:
				ui_audio.play_residence("locked_thud")
			return true
		elif kc == KEY_Q or kc == KEY_E or (kc == KEY_TAB and not (focus_owner is TabBar)):
			if drawer_was_open and browser.journal_tabs != null:
				var tabs: TabBar = browser.journal_tabs
				if tabs.tab_count >= 2:
					if not tabs.is_tab_disabled(1):
						if focus_owner != null and focus_owner is BaseButton:
							focus_owner.release_focus()
						tabs.current_tab = 1 - tabs.current_tab
					elif ui_audio != null:
						ui_audio.play_residence("locked_thud")
					return true
		elif (kc == KEY_SPACE or kc == KEY_ENTER) and not (focus_owner is BaseButton):
			if drawer_was_open:
				var tab_idx: int = browser.journal_tabs.current_tab if browser.journal_tabs != null else 0
				var btn: Button = refs.upgrade if tab_idx == 0 else refs.forge
				if btn != null and btn.visible:
					if not btn.disabled:
						if browser.has_method("pulse_action_button"):
							browser.pulse_action_button(tab_idx)
						btn.pressed.emit()
					else:
						if ui_audio != null:
							ui_audio.play_residence("locked_thud")
						if browser.has_method("nudge_blocked_action"):
							browser.nudge_blocked_action(tab_idx)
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
	elif active_page == "forge" and pages.has("forge"):
		if kc == KEY_Q or kc == KEY_E:
			var order: Array = pages.forge.STATION_ORDER
			var cur_idx: int = order.find(String(pages.forge.active_station))
			var step := -1 if kc == KEY_Q else 1
			var next_idx: int = 0 if cur_idx < 0 else posmod(cur_idx + step, order.size())
			pages.forge.open_station(String(order[next_idx]))
			return true
	elif active_page == "shop" and pages.has("shop"):
		if kc == KEY_Q or kc == KEY_E:
			pages.shop.step_station(-1 if kc == KEY_Q else 1)
			return true
	elif active_page == "bag" and pages.has("bag"):
		if kc == KEY_Q or kc == KEY_E:
			pages.bag.step_category(-1 if kc == KEY_Q else 1)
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
	var router := _services().input
	if router.match_action(event, InputActions.NAV_BACK):
		_handle_back_action(true)
		viewport.set_input_as_handled()
		return
	if modal.visible or router.is_text_input_focused(viewport):
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var page_idx := InputActions.matched_page_index(event)
	if page_idx >= 0 and page_idx < PAGE_NAMES.size():
		_navigate(PAGE_NAMES.keys()[page_idx])
		viewport.set_input_as_handled()
		return
	if router.match_action(event, InputActions.NAV_SHOP) and pages.has("shop"):
		_navigate("shop")
		viewport.set_input_as_handled()
		return
	if router.match_action(event, InputActions.NAV_BAG) and pages.has("bag"):
		_navigate("bag")
		viewport.set_input_as_handled()
		return
	if _handle_page_shortcuts(event, viewport):
		viewport.set_input_as_handled()

func _request_quit() -> void:
	if modal != null and modal.visible:
		dialog_window.grab_focus()
		return
	quit_requested.emit()

## 数字缩写：只换单位，不编造精度（统一委托 CopyFormat.amount_short_exact）。
func _number(value: int) -> String:
	return CopyFormat.amount_short_exact(value)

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
