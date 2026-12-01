extends Control
@export var defer_secondary_pages := false
const SecondaryPages = preload("res://scripts/views/shared/secondary_pages.gd")
const PagePresenter = preload("res://scripts/views/shared/game_page_presenter.gd")
const Motion = preload("res://scripts/views/shared/ui_motion.gd")
const Bindings = preload("res://scripts/views/shared/scene_bindings.gd")
## View: display snapshots and emit user intentions; no gameplay or disk access.
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const HoverPlacement = preload("res://scripts/views/shared/hover_placement.gd")
const WindowMode = preload("res://scripts/views/shared/window_mode.gd")
const CharacterLibrary = preload("res://scripts/views/shared/character_library.gd")
## 界面只读定义表里的"常量名"（比如刷新天赋的默认价），不自己去算数值。
const Data = preload("res://scripts/models/game_data.gd")
const CharacterBrowser = preload("res://scripts/views/shared/character_browser.gd")
const SeasonalSlipToast = preload("res://scripts/views/shared/seasonal_slip_toast.gd")
const AlmanacArt = preload("res://scripts/views/camp/almanac_art.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
static var PAGE_NAMES: Dictionary = Glossary.PAGE_NAMES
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
var _owns_services := false
var surface_effects: Node
var motion_feedback: Node
const AudioItems := preload("res://scripts/models/bag_shop.gd")
const AudioItemEffects := preload("res://scripts/contracts/item_effects.gd")

const CampMusic := preload("res://scripts/views/shared/camp_music.gd")
var music: CampMusic
var ui_audio: Node
var _resource_values := {}
var presentation: Dictionary = {}
var _domain_rev: Dictionary = {}
var _camp_clock_text := "12:00"
var camp_progress := {"fraction": 0.0, "remaining": 0.0}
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
var selected_visual: String:
	get: return pages.roster.selected_visual
	set(value): pages.roster.selected_visual = value
var events: Array[String] = []
var active_page := "expedition"
var management_window: Window
var dialog_window: Window
var seasonal_showcase_window: Window
var selected_hero: String:
	get: return pages.roster.selected_hero
	set(value): pages.roster.selected_hero = value
var roster_filter: int:
	get: return pages.roster.roster_filter
	set(value): pages.roster.roster_filter = value
var _roster_drawer_pinned := false
var roster_team: int:
	get: return pages.roster.roster_team
	set(value): pages.roster.roster_team = value
var modal: Control
var modal_action: Callable
var modal_previous_focus: WeakRef
var offline_reward := {}
var save_status := GameText.interface("game_view.save_status")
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
var codex_page: Control
var codex_entry: Button
var restore_available := false
var backup_info := {}
var fps_cap := 60
var master_volume := 100
var _last_nonzero_volume := 100
var _last_nonzero_bgm := 100
var start_compact_enabled := false
var villager_bubbles_enabled := true
var _last_chime_ms := 0
var ui_sfx_enabled := true
var _dragging_volume := false
var _dragging_bgm := false
var climate_chronicle := {"phenomena": [], "terms": []}
## 工坊的"材料栏"：合并到场景化界面时丢掉了，这里用兼容层补回来（见 _build_forge_materials）。
## 秘银也列在里面——它是货币不是材料线，只在顶栏出现的话玩家不知道去哪攒。
var forge_materials: Container
## 大厅面板：还没入队的那批人（名字/职业/天赋都是本局掷的）。
var lobby_rows: VBoxContainer
var lobby_header: Button
## 居所详情里的天赋块（见 _build_talent_block）。只读：天赋随人固定，没有刷新入口。
var talent_block: VBoxContainer:
	get: return pages.roster.talent_block
var talent_rows: BoxContainer:
	get: return pages.roster.talent_rows
var talent_attempt: Label:
	get: return pages.roster.talent_attempt
var talent_talisman_btn: Button:
	get: return pages.roster.talent_talisman_btn


const SHELL_DOMAINS := ["common", "calendar", "clock", "roster", "neighbors", "achievements", "economy"]
const FloatingReminders = preload("res://scripts/contracts/floating_reminders.gd")
const CampNpcOverlays = preload("res://scripts/views/camp/camp_npc_overlays.gd")
var npc_overlays: CampNpcOverlays
var _project_domains := Callable()
var _visual_catalog: Array = []


func bind_snapshot_source(source: Callable) -> void:
	_project_domains = source


func refresh_model_projection() -> void:
	var projection: Dictionary = _project_domains.call(SHELL_DOMAINS)
	render_model_snapshot(projection.snapshot, projection.revisions)


func render(snapshot: Dictionary) -> void:
	render_model_snapshot(snapshot.duplicate(true), {})


## The controller hands off the already detached model snapshot.
func render_model_snapshot(snapshot: Dictionary, domain_rev: Dictionary) -> void:
	_domain_rev = domain_rev
	presentation = snapshot
	if _visual_catalog != presentation.catalog:
		_visual_catalog = presentation.catalog.duplicate(true)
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
	if refs.has("camp_progress") and management_window.visible and active_page == "camp":
		pages.camp.update_progress(camp_progress)

func _sync_dock_progress() -> void:
	if camp_dock == null:
		return
	camp_dock.set_camp_progress(float(camp_progress.get("fraction", 0.0)))

func _ready() -> void:
	_bind_scene()
	management_window.set_meta(HoverPlacement.SURFACE, refs.management_surface)
	get_tree().node_added.connect(_on_tooltip_node_added)
	_build_extras()
	surface_effects = preload("res://scripts/views/shared/ui_surface_effects.gd").new()
	add_child(surface_effects)
	surface_effects.configure(self)
	ui_audio = preload("res://scripts/views/shared/ui_audio.gd").new()
	ui_audio.name = "UIAudio"
	add_child(ui_audio)
	music = CampMusic.new()
	music.battle_mix_probe = ui_audio.battle_mix_busy
	music.name = "CampMusic"
	add_child(music)
	for window in [get_window(), management_window, dialog_window]:
		window.visibility_changed.connect(_sync_audio_context)
	motion_feedback = Motion.new()
	motion_feedback.name = "InterfaceMotion"
	add_child(motion_feedback)
	pages.camp.lobby_audio = ui_audio
	pages.camp.lobby_motion = motion_feedback
	motion_feedback.audio = ui_audio
	motion_feedback.configure(self, func(): return management_window.visible or dialog_window.visible)
	if pages.has("settings") and pages.settings.has_method("bind_feedback"):
		pages.settings.bind_feedback(ui_audio, motion_feedback)
	if refs.has("roster_browser") and is_instance_valid(refs.roster_browser):
		refs.roster_browser.character_presented.connect(func(): motion_feedback.reveal(refs.roster_browser.portrait_view))
	window_mode.layout_changed.connect(_adapt_layout)
	window_mode.configure(get_window(), management_window, dialog_window, seasonal_showcase_window)
	window_mode.menu_action_requested.connect(handle_desktop_action)
	window_mode.preferences_changed.connect(_save_settings)
	pages.roster.bind_presentation(refs.roster_browser.cards, visual_members, character_library, ui_audio)
	pages.roster.action_requested.connect(action_requested.emit)
	_register_core_services()
	if not defer_secondary_pages:
		for key in SecondaryPages.SCENES:
			_services().pages.mount_page(key)
	_refresh()
	_return_to_camp()


func _services() -> AppServices:
	if services != null:
		return services
	services = AppServices.of(self)
	if services == null:
		services = AppServices.new()
		_owns_services = true
		AppServices.install(self, services)
	return services


func bind_services(app_services: AppServices) -> void:
	if app_services == null:
		return
	if _owns_services and services != app_services:
		services.dispose()
		_owns_services = false
	if AppServices.of(self) != app_services:
		AppServices.install(self, app_services)
	services = app_services
	_register_core_services()
	_sync_camp_page_environment()


func _on_tooltip_node_added(node: Node) -> void:
	HoverPlacement.on_node_added(node, self)


func _exit_tree() -> void:
	if _owns_services:
		services.dispose()
		AppServices.uninstall(self)
		services = null
		_owns_services = false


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
		svc.pages.register("camp", pages.camp, {"audio_domain": AudioService.DOMAIN_CAMP})
	for key in SecondaryPages.SCENES:
		var config := {"audio_domain": SecondaryPages.AUDIO_DOMAINS.get(key, &"")}
		svc.pages.register_factory(key, SecondaryPages.mount.bind(self, key), config)
		if pages.has(key):
			svc.pages.register(key, pages[key], config)
	pages.camp.shop_factory = svc.pages.mount_page.bind("shop")
	if pages.has("roster"):
		svc.pages.register("roster", pages.roster, {"extra_motion_method": &"set_npc_motion_enabled"})
	if pages.has("settings"):
		svc.pages.register("settings", pages.settings)
	svc.pages.register_factory("achievements", _build_achievement_panel, {"audio_domain": AudioService.DOMAIN_ACHIEVEMENT})
	if is_instance_valid(achievement_page):
		svc.pages.register("achievements", achievement_page, {"audio_domain": AudioService.DOMAIN_ACHIEVEMENT})
	svc.pages.register_factory("codex", _build_codex_panel, {"audio_domain": AudioService.DOMAIN_CODEX})
	if is_instance_valid(codex_page):
		svc.pages.register("codex", codex_page, {"audio_domain": AudioService.DOMAIN_CODEX})
	if is_instance_valid(expedition):
		svc.pages.register("expedition", expedition)
	if is_instance_valid(floating_status):
		svc.pages.register("floating_status", floating_status, {"is_page": false, "motion_method": &"set_motion_enabled"})
	if is_instance_valid(seasonal_slip_mgmt):
		svc.pages.register("seasonal_slip_mgmt", seasonal_slip_mgmt, {"is_page": false})
	if refs.has("offline_receipt") and is_instance_valid(refs.offline_receipt):
		svc.pages.register("offline_receipt", refs.offline_receipt, {"is_page": false})
	if refs.has("roster_browser") and is_instance_valid(refs.roster_browser):
		svc.pages.register("roster_browser", refs.roster_browser, {"is_page": false})
	_register_back_handlers(svc.input)


func _register_back_handlers(router: InputRouter) -> void:
	router.clear()
	router.register_back_handler(&"modal", InputRouter.PRIORITY_MODAL, func() -> bool:
		if modal != null and modal.visible:
			_close_modal()
			return true
		return false)
	router.register_back_handler(&"camp_ribbons", InputRouter.PRIORITY_OVERLAY, func() -> bool:
		return not management_window.visible and is_instance_valid(camp_dock) and camp_dock.is_visible_in_tree() and camp_dock.close_ribbons(), false, true)
	router.register_back_handler(&"battle_card_or_deployment", InputRouter.PRIORITY_OVERLAY, func() -> bool:
		return management_window.visible and active_page == "expedition" and expedition.battle_layer.handle_keyboard_back(), false, true)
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
	pages.camp.lobby_refresh_requested.connect(func(): action_requested.emit("lobby", ""))
	pages.camp.recruit_requested.connect(func(id: String): action_requested.emit("recruit", id))
	pages.camp.inspect_requested.connect(_inspect_lobby_candidate)
	if pages.camp.has_signal("npc_interact_requested"):
		pages.camp.npc_interact_requested.connect(_dispatch_npc_interact)
	if pages.camp.has_signal("bag_item_use_requested"):
		pages.camp.bag_item_use_requested.connect(func(item_id: String):
			action_requested.emit("bag_use", item_id))
	if pages.camp.has_signal("npc_codex_requested"):
		pages.camp.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id))
	if pages.camp.has_signal("npc_welcome_acknowledged"):
		pages.camp.npc_welcome_acknowledged.connect(func(tier: int):
			action_requested.emit("npc_welcome_ack", str(tier)))
	if pages.camp.has_signal("festival_ritual_requested"):
		pages.camp.festival_ritual_requested.connect(func(occasion_id: String):
			action_requested.emit("camp_festival_ritual", occasion_id))
	if pages.camp.has_signal("forge_smelt_requested"):
		pages.camp.forge_smelt_requested.connect(func(mat_id: String):
			_open_forge_station("smelt", "", mat_id))
	if pages.has("roster") and pages.roster.has_signal("floor_audio_requested"):
		pages.roster.floor_audio_requested.connect(func(kind: String):
			if ui_audio != null:
				ui_audio.play_residence(kind))
	if pages.has("roster") and pages.roster.has_signal("npc_interact_requested"):
		pages.roster.npc_interact_requested.connect(_dispatch_npc_interact)
	if pages.has("roster") and pages.roster.has_signal("npc_codex_requested"):
		pages.roster.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id))
	if pages.has("roster") and pages.roster.has_signal("npc_veranda_requested"):
		pages.roster.npc_veranda_requested.connect(_open_neighbor_from_dock)
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.character_clicked.connect(_on_hall_character_clicked)
		pages.roster.visual_shortcut_requested.connect(func(id: String): _select_visual(id, true))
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
	if floating_status.has_signal("page_requested"):
		floating_status.page_requested.connect(_toggle_navigate)
	if floating_status.has_signal("team_requested"):
		floating_status.team_requested.connect(_open_expedition_team_from_dock)
	if floating_status.has_signal("reminder_requested"):
		floating_status.reminder_requested.connect(_open_floating_reminder)
	if floating_status.has_signal("sound_requested"):
		floating_status.sound_requested.connect(_play_floating_sound)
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
	if camp_dock.has_signal("storehouse_requested"):
		camp_dock.storehouse_requested.connect(_open_storehouse_from_dock)
	camp_dock.expedition_team_requested.connect(_open_expedition_team_from_dock)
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
	if camp_dock.has_signal("occasion_changed"):
		camp_dock.occasion_changed.connect(func(_fest: String, _ev: String):
			_sync_audio_context()
			if window_mode.compact and not presentation.is_empty():
				_update_floating())
	if camp_dock.has_signal("scenery_audio_requested"):
		camp_dock.scenery_audio_requested.connect(func(kind: String):
			if is_instance_valid(ui_audio) and ui_sfx_enabled and not window_mode.concealed:
				ui_audio.play_camp(kind))
	_make_dock_drag_handle(refs.dock_drag)
	camp_dock.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not event.double_click and event.position.y < camp_dock.TOP and (modal == null or not modal.visible):
			if not camp_dock.is_resource_strip_point(event.position):
				window_mode.drag(get_window()))
	expedition.team_status_changed.connect(camp_dock.set_expedition_team_status)
	expedition.team_status_changed.connect(_on_expedition_team_status_celebration)
	expedition.region_changed.connect(_sync_audio_context)
	pages.camp.room_changed.connect(_sync_audio_context)
	if pages.has("forge") and pages.forge.has_signal("station_changed"):
		pages.forge.station_changed.connect(func(_st: String): _sync_audio_context())
	expedition.settlement_state_changed.connect(func(_waiting: bool): _sync_audio_context())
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
	expedition.sound_requested.connect(_play_expedition_audio)
	expedition.battle_layer.positioned_sound_requested.connect(_play_expedition_audio)
	expedition.battle_layer.visibility_changed.connect(_sync_expedition_frame)
	# 战斗结算仍可跳转到完整的旅团整备页。
	expedition.team_selection_requested.connect(func(): _open_party_management(expedition.selected_team))
	expedition.party_member_requested.connect(func(id): _open_party_management(expedition.selected_team, id))
	expedition.codex_monster_requested.connect(func(visual_id: String): open_codex_entry("monsters", visual_id))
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
	if refs.roster_browser.has_signal("camp_expand_requested"):
		refs.roster_browser.camp_expand_requested.connect(func():
			_navigate("camp")
			if pages.camp.has_method("open_drawer"):
				pages.camp.open_drawer("expansion"))
	if refs.roster_browser.has_signal("forge_workshop_requested"):
		refs.roster_browser.forge_workshop_requested.connect(func(member_id: String):
			_open_forge_station("inscriptions", member_id))
	roster_cards = refs.roster_browser.cards
	for role in character_library.roles("Humans"):
		var id := str(role.id)
		refs.roster_browser.add_character(character_library, id)

func _connect_scene_actions(node: Node) -> void:
	if node.has_meta("game_action"):
		var action: Dictionary = node.get_meta("game_action")
		node.pressed.connect(Callable(self, action.method).bindv(action.get("arguments", [])))
	for child in node.get_children():
		_connect_scene_actions(child)


## Connect authored camp sections and compose the remaining optional panels.
func _build_extras() -> void:
	lobby_rows = pages.camp.visitors
	lobby_header = pages.camp.swap
	forge_materials = pages.camp.materials
	_bind_settings_controls()
	codex_entry = nav.codex


func _inspect_lobby_candidate(id: String) -> void:
	# Inspect the exact slot offered here, including its current talents.
	refs.search.text = ""
	_filter_roster(0)
	_select_hero(id)
	_navigate("roster")
	refs.roster_browser.journal_tabs.current_tab = 0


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
	if refs.has("precipitation"):
		refs.precipitation.toggled.connect(func(enabled: bool):
			camp_dock.set_precipitation_enabled(enabled)
			_save_settings())
	if refs.has("seasonal_particles"):
		refs.seasonal_particles.toggled.connect(func(enabled: bool):
			camp_dock.set_seasonal_particles_enabled(enabled)
			_save_settings())
	if refs.has("festival_decor"):
		refs.festival_decor.toggled.connect(func(enabled: bool):
			camp_dock.set_festival_decor_enabled(enabled)
			if pages.has("camp") and pages.camp.has_method("set_festival_decor_enabled"):
				pages.camp.set_festival_decor_enabled(enabled)
			_save_settings())
	if pages.settings.has_signal("daylight_mode_chosen"):
		pages.settings.daylight_mode_chosen.connect(func(mode: String):
			camp_dock.set_daylight_mode(mode)
			pages.settings.show_daylight_mode(camp_dock.daylight_mode)
			_save_settings())
	if refs.has("villager_bubbles"):
		refs.villager_bubbles.toggled.connect(func(enabled: bool):
			villager_bubbles_enabled = enabled
			camp_dock.set_villager_bubbles_enabled(enabled)
			_save_settings())
	if refs.has("start_compact"):
		refs.start_compact.toggled.connect(func(enabled: bool):
			start_compact_enabled = enabled
			_save_settings())
	if refs.has("ambient_audio"):
		refs.ambient_audio.toggled.connect(func(enabled: bool):
			_apply_ambient_audio(enabled)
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
	refs.battle_audio.toggled.connect(func(on: bool):
		_services().audio.set_bus_muted(AudioService.BUS_SFX, not on)
		_save_settings())
	if refs.has("bgm_mute"):
		refs.bgm_mute.pressed.connect(_toggle_bgm_mute)
	var music_slider: HSlider = refs.bgm_volume
	music_slider.drag_started.connect(func(): _dragging_bgm = true)
	music_slider.value_changed.connect(func(level: float):
		var bgm := clampi(roundi(level), 0, 100)
		if bgm > 0:
			_last_nonzero_bgm = bgm
		_services().audio.set_bus_volume(AudioService.BUS_BGM, bgm)
		pages.settings.show_bgm_volume(bgm)
		_sync_audio_context()
		if not _dragging_bgm: _save_settings())
	music_slider.drag_ended.connect(func(changed: bool):
		_dragging_bgm = false
		if changed: _save_settings())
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
			_services().audio.set_ui_sfx_enabled(enabled)
			if enabled and ui_audio != null and ui_audio.has_method("play_settings"):
				ui_audio.play_settings("bolt_on")
			_save_settings())
	_services().pages.register("settings", pages.settings)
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
	show_message(GameText.interface("game_view.reset_climate_auto"))


func _apply_fps_cap() -> void:
	if is_instance_valid(motion_feedback):
		motion_feedback.set_fps_cap(fps_cap)
		motion_feedback.set_background_silent(window_mode != null and window_mode.concealed)


func _apply_ambient_audio(value: bool) -> void:
	_services().audio.set_ambient_enabled(value)
	camp_dock.set_ambient_audio_enabled(value)
	expedition.set_ambient_audio_enabled(value)

var _team_won_flags: Array[bool] = [false, false]

func _on_expedition_team_status_celebration(team: int, snapshot: Dictionary) -> void:
	if team < 0 or team >= _team_won_flags.size():
		return
	var won := bool(snapshot.get("settlement", {}).get("won", false))
	if won and not _team_won_flags[team]:
		_team_won_flags[team] = true
		if is_instance_valid(camp_dock) and camp_dock.has_method("trigger_milestone_celebration"):
			camp_dock.trigger_milestone_celebration("victory")
	elif not won:
		_team_won_flags[team] = false

func play_action_success(action: String, payload: String) -> void:
	var cue := ""
	match action:
		"camp_festival_ritual":
			var occ_id: String = payload if not payload.is_empty() else (String(camp_dock.active_festival_id) if not String(camp_dock.active_festival_id).is_empty() else String(camp_dock.active_event_id))
			cue = ui_audio.ritual_cue_for(occ_id) if is_instance_valid(ui_audio) and ui_audio.has_method("ritual_cue_for") else "ritual_bells"
			if is_instance_valid(camp_dock) and camp_dock.has_method("trigger_festival_celebration"):
				camp_dock.trigger_festival_celebration(occ_id)
			if pages.has("camp") and is_instance_valid(pages.camp) and pages.camp.has_method("trigger_festival_celebration"):
				pages.camp.trigger_festival_celebration(occ_id)
			if is_instance_valid(music) and music.has_method("duck_for_cue"):
				music.duck_for_cue(-4.0, 0.55)
		"expand":
			cue = "festival_kagura_bell"
			if is_instance_valid(camp_dock) and camp_dock.has_method("trigger_milestone_celebration"):
				camp_dock.trigger_milestone_celebration("upgrade")
			if pages.has("camp") and is_instance_valid(pages.camp) and pages.camp.has_method("trigger_festival_celebration"):
				pages.camp.trigger_festival_celebration("new_year")
		"forge_smelt": cue = "furnace_bellows"
		"npc_interact":
			var verb := payload.get_slice("@", 1)
			if verb == "tea_party" and is_instance_valid(camp_dock.ambient_audio):
				camp_dock.ambient_audio.add_room_activity()
			elif verb == "festival":
				cue = "festival_kagura_bell"
	if action.begins_with("forge_") and is_instance_valid(camp_dock.ambient_audio):
		camp_dock.ambient_audio.add_room_activity()
	if action.begins_with("shop_buy_") or action == "camp_caravan_buy":
		cue = "purchase_receipt"
	elif action.begins_with("shop_sell_"):
		cue = "sale_receipt"
	elif action == "forge_apply_oil" and active_page in ["bag", "expedition"]:
		cue = "oil_apply"
	elif action == "bag_use":
		var item := AudioItems.item_def(payload.get_slice("@", 0))
		var effect := AudioItemEffects.spec(String(item.get("use_kind", "")))
		match effect.get("handler", ""):
			"weather": cue = "incense_chime"
			"wood", "materials", "gift", "recruit": cue = "item_unwrap"
			"charge": cue = "oil_apply" if item.get("use_kind") == "temper_forge" else "item_uncork"
			_: cue = "item_uncork"
	if not cue.is_empty() and is_instance_valid(ui_audio):
		ui_audio.play(cue, -16.0)


func _play_expedition_audio(kind: String, volume: float, side := 0) -> void:
	if not is_instance_valid(ui_audio):
		return
	if kind == "wave_drum" and is_instance_valid(music) and music.owns_wave_downbeat():
		return
	if not ui_audio.play_expedition(kind, volume, side):
		return
	if not is_instance_valid(music) or AudioServer.is_bus_mute(0):
		return
	var sfx_bus := AudioService.resolve_bus(AudioService.BUS_SFX)
	if AudioServer.is_bus_mute(AudioServer.get_bus_index(sfx_bus)):
		return
	match kind:
		"battle_start", "boss_windup": music.duck_for_cue(-3.0, 0.22)
		"ally_down": music.duck_for_cue(-2.5, 0.22)
		"boss_down": music.duck_for_cue(-4.5, 0.36)
		"victory_stamp", "mutual_stamp", "timeout_drum", "wipe_drum", "defeat_drum":
			music.duck_for_cue(-6.0, 0.46)


func _sync_audio_context() -> void:
	if not is_inside_tree() or not is_instance_valid(music) or not music.is_node_ready():
		return
	var dock_window := get_window()
	var management_open := management_window.visible and management_window.mode != Window.MODE_MINIMIZED
	var dialog_open := dialog_window.visible and dialog_window.mode != Window.MODE_MINIMIZED
	var full_camp_visible := not window_mode.compact and not window_mode.concealed and dock_window.visible and dock_window.mode != Window.MODE_MINIMIZED
	var compact_visible := window_mode.compact and not window_mode.concealed and dock_window.visible and dock_window.mode != Window.MODE_MINIMIZED
	var visible_window := full_camp_visible or management_open or dialog_open
	var audio := _services().audio
	# The headless backend has no native window, but still exposes user bus settings to tests.
	var headless := DisplayServer.get_name() == "headless"
	var concealed_silent := window_mode.concealed if headless else not (visible_window or compact_visible)
	var compact_only := window_mode.compact and not window_mode.concealed and not management_open and not dialog_open
	audio.set_window_silent(concealed_silent)
	audio.set_compact_quiet(compact_only)
	if is_instance_valid(expedition):
		expedition.set_audio_window_visible(not concealed_silent and not compact_only and (management_open or headless))
	var battle := false
	if active_page == "expedition" and (management_open or headless):
		battle = expedition.has_audible_battle()
	var audible := visible_window and master_volume > 0 and audio.get_bus_volume(AudioService.BUS_BGM) > 0
	var location := active_page if management_open or headless else "dock"
	if location == "camp" and not pages.camp.active_drawer.is_empty():
		location = pages.camp.active_drawer
	elif location == "expedition":
		location = expedition.music_region()
	if is_instance_valid(camp_dock.ambient_audio):
		var space := location if not location.begins_with("region_") and active_page != "expedition" else ""
		if not management_open and not headless:
			space = "dock"
		camp_dock.ambient_audio.set_space(space, visible_window and master_volume > 0)
		if space == "forge" and pages.has("forge") and "active_station" in pages.forge:
			camp_dock.ambient_audio.set_forge_station(String(pages.forge.active_station))
	var route_moving := Callable(expedition, &"is_music_route_moving") if location.begins_with("region_") and not battle else Callable()
	var battle_cue: Dictionary = expedition.battle_music_context() if active_page == "expedition" and (management_open or headless) else {}
	var active_occ := ""
	var weather_mood := "clear"
	if is_instance_valid(camp_dock):
		active_occ = camp_dock.active_festival_id if not camp_dock.active_festival_id.is_empty() else camp_dock.active_event_id
		var w_idx := int(camp_dock.conditions.get("weather", 0))
		var p_ids: Array = camp_dock.phenomena.get("active_ids", [])
		if p_ids.has("aurora") or p_ids.has("blood_moon") or p_ids.has("double_rainbow") or p_ids.has("meteors"):
			weather_mood = "celestial"
		elif w_idx in [5, 7, 8, 9, 10, 11, 20, 22, 26]:
			weather_mood = "storm"
		elif w_idx in [4, 6, 14, 16, 17, 24]:
			weather_mood = "snow_still"
		elif w_idx in [2, 3, 12, 13, 15, 23, 25]:
			weather_mood = "gentle_wet"
	music.set_context(audible, camp_dock.daylight.x >= 0.5, battle, refs.motion.button_pressed,
		location, route_moving, battle and expedition.is_viewed_battle_paused(), battle_cue, active_occ, weather_mood)

func _show_audio_channels() -> void:
	var audio := _services().audio
	var bgm := audio.get_bus_volume(AudioService.BUS_BGM)
	if bgm > 0:
		_last_nonzero_bgm = bgm
	refs.bgm_volume.set_value_no_signal(bgm)
	pages.settings.show_bgm_volume(bgm)
	refs.battle_audio.set_pressed_no_signal(not audio.is_bus_muted(AudioService.BUS_SFX))
	pages.settings.sync_switches()
	_sync_audio_context()

func _apply_master_volume() -> void:
	_services().audio.set_bus_volume(AudioService.BUS_MASTER, master_volume)
	_sync_audio_context()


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


func _toggle_bgm_mute() -> void:
	var audio := _services().audio
	var cur := audio.get_bus_volume(AudioService.BUS_BGM)
	var next_vol := 0 if cur > 0 else clampi(_last_nonzero_bgm, 10, 100)
	if cur > 0:
		_last_nonzero_bgm = cur
	audio.set_bus_volume(AudioService.BUS_BGM, next_vol)
	if refs.has("bgm_volume"):
		refs.bgm_volume.set_value_no_signal(float(next_vol))
	pages.settings.show_bgm_volume(next_vol)
	_sync_audio_context()
	_save_settings()
	if next_vol > 0:
		_play_volume_chime()


func _reset_default_preferences() -> void:
	fps_cap = 60
	master_volume = 100
	_last_nonzero_volume = 100
	_last_nonzero_bgm = 100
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
	for weather_ref in ["precipitation", "seasonal_particles", "festival_decor", "villager_bubbles"]:
		if refs.has(weather_ref):
			refs[weather_ref].set_pressed_no_signal(true)
	start_compact_enabled = false
	villager_bubbles_enabled = true
	if refs.has("start_compact"):
		refs.start_compact.set_pressed_no_signal(false)
	camp_dock.set_daylight_mode("cycle")
	pages.settings.show_daylight_mode("cycle")
	camp_dock.set_villager_bubbles_enabled(true)
	camp_dock.set_thunder_enabled(true)
	camp_dock.set_precipitation_enabled(true)
	camp_dock.set_seasonal_particles_enabled(true)
	camp_dock.set_festival_decor_enabled(true)
	if pages.has("camp") and pages.camp.has_method("set_festival_decor_enabled"):
		pages.camp.set_festival_decor_enabled(true)
	pages.settings.sync_switches()
	pages.settings.show_volume(100)
	pages.settings.show_fps(60)
	window_mode.set_scale(0.0)
	window_mode.set_dock_pinned(true)
	window_mode.set_pinned(management_window, false)
	camp_dock.set_thunder_enabled(true)
	_apply_ambient_audio(true)
	_services().audio.apply_preferences({})
	_show_audio_channels()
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


func _sync_camp_page_environment(event: StringName = &"", minute := -1) -> void:
	_record_climate_chronicle()
	var env := PageContract.make_environment(camp_dock, presentation)
	if not env.is_empty():
		var page_env := PageContract.make_page_environment(camp_dock, _camp_clock_text, climate_chronicle, event, minute)
		_services().pages.broadcast_environment(env, page_env)
	_check_seasonal_arrival_slips()
	if event != &"" and management_window.visible:
		_services().pages.present_environment(active_page, presentation)


func _mount_seasonal_slips() -> void:
	if seasonal_showcase_window == null:
		seasonal_showcase_window = Window.new()
		seasonal_showcase_window.name = "SeasonalShowcaseWindow"
		seasonal_showcase_window.visible = false
		seasonal_showcase_window.borderless = true
		seasonal_showcase_window.transparent = true
		seasonal_showcase_window.transparent_bg = true
		seasonal_showcase_window.always_on_top = true
		seasonal_showcase_window.unresizable = true
		seasonal_showcase_window.unfocusable = true
		seasonal_showcase_window.gui_embed_subwindows = true
		seasonal_showcase_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		seasonal_showcase_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		add_child(seasonal_showcase_window)
	if seasonal_slip_mgmt == null:
		seasonal_slip_mgmt = SeasonalSlipToast.new()
		seasonal_slip_mgmt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		seasonal_slip_mgmt.almanac_requested.connect(_navigate.bind("almanac"))
		seasonal_slip_mgmt.dismissed.connect(func():
			if is_instance_valid(seasonal_showcase_window) and not seasonal_slip_mgmt.is_showing():
				seasonal_showcase_window.visible = false)
		seasonal_showcase_window.add_child(seasonal_slip_mgmt)
	if npc_overlays == null and refs.has("management_surface"):
		npc_overlays = CampNpcOverlays.new()
		npc_overlays.interact_requested.connect(_dispatch_npc_interact)
		npc_overlays.sound_requested.connect(func(kind: String):
			if ui_audio != null:
				ui_audio.play_camp_npc(kind))
		refs.management_surface.add_child(npc_overlays)
	seasonal_slip_dock = null


func show_seasonal_slip(title: String, subtitle: String, stamp_tex: Texture2D, accent := Color("9c3e2e"), duration := 5.5, context: Dictionary = {}) -> void:
	_services().notifications.post_slip(title, subtitle, stamp_tex, accent, duration, "", 0, context)


func _present_seasonal_slip(title: String, subtitle: String, stamp_tex: Texture2D, accent := Color("9c3e2e"), duration := 5.5, context: Dictionary = {}) -> void:
	if window_mode.is_hidden_to_tray():
		return
	_mount_seasonal_slips()
	if seasonal_slip_mgmt == null or seasonal_showcase_window == null:
		return
	var ctx := context.duplicate(true)
	if not ctx.has("scene_state"):
		ctx["scene_state"] = _live_showcase_scene_state()
	seasonal_slip_mgmt.set_daylight(camp_dock.daylight if is_instance_valid(camp_dock) else Vector3.ZERO)
	window_mode.sync_showcase()
	seasonal_showcase_window.unfocusable = true
	seasonal_showcase_window.visible = true
	seasonal_slip_mgmt.present_slip(title, subtitle, stamp_tex, accent, duration, ctx)
	call_deferred("_sync_window_shape")
	if ui_audio != null and ui_audio.has_method("play_almanac"):
		ui_audio.play_almanac("ink_brush")


func _live_showcase_scene_state() -> Dictionary:
	if not is_instance_valid(camp_dock) or camp_dock.conditions.is_empty():
		return {"season": 0, "weather": 0, "day_num": 1, "minute": 600.0}
	var cond: Dictionary = camp_dock.conditions
	var day_num := maxi(1, int(cond.get("day", 1)))
	var s_idx := clampi(int(cond.get("season", 0)), 0, 3)
	var w_idx := clampi(int(cond.get("weather", 0)), 0, camp_dock.Calendar.WEATHERS.size() - 1)
	var minute := float(camp_dock.preview_minute) if camp_dock.preview_minute >= 0 else float(camp_dock.current_minute)
	var sun: Dictionary = camp_dock.Calendar.sun_window_at(day_num, s_idx)
	var dl: Vector3 = camp_dock.Calendar.daylight_at_minute(minute, float(sun.sunrise), float(sun.sunset))
	var wind := float(camp_dock.wind)
	var cel: Dictionary = camp_dock.Calendar.celestial_at(day_num, s_idx, minute)
	var phen: Dictionary = camp_dock.Calendar.phenomena_at(day_num, s_idx, w_idx, minute, wind, float(camp_dock.temperature), dl.x)
	var term: Dictionary = camp_dock.Calendar.solar_term_at(day_num, s_idx)
	return {
		"season": s_idx,
		"weather": w_idx,
		"day_num": day_num,
		"minute": minute,
		"daylight": dl,
		"wind": wind,
		"celestial": cel,
		"phenomena": phen,
		"festival_id": String(cond.get("festival_id", "")),
		"event_id": String(cond.get("special_event_id", "")),
		"term_decor": String(term.get("decor", "")),
	}


func _build_showcase_scene_state(day_num: int, s_idx: int, w_idx: int, minute: float, fest_id := "", ev_id := "", term_decor := "", boost_phenom := "") -> Dictionary:
	var Cal = camp_dock.Calendar
	var sun: Dictionary = Cal.sun_window_at(day_num, s_idx)
	var dl: Vector3 = Cal.daylight_at_minute(minute, float(sun.sunrise), float(sun.sunset))
	var cel: Dictionary = Cal.celestial_at(day_num, s_idx, minute)
	var wind := 0.16
	var phen: Dictionary = Cal.phenomena_at(day_num, s_idx, w_idx, minute, wind, 16.0, dl.x).duplicate(true)
	if not boost_phenom.is_empty():
		phen[boost_phenom] = 1.0
	var atmo: Dictionary = Cal.vista_atmosphere(w_idx)
	var snow := maxf(float(atmo.snow), 0.85 if boost_phenom == "first_snow" else 0.0)
	var rain := maxf(float(atmo.rain), 0.45 if boost_phenom == "sunshower" else 0.0)
	return {
		"season": s_idx,
		"weather": w_idx,
		"day_num": day_num,
		"minute": minute,
		"daylight": dl,
		"wind": wind,
		"rain": rain,
		"snow": snow,
		"hail": float(atmo.hail),
		"mist": float(atmo.mist),
		"frost": float(atmo.frost),
		"celestial": cel,
		"phenomena": phen,
		"festival_id": fest_id,
		"event_id": ev_id,
		"term_decor": term_decor,
	}


func _check_seasonal_arrival_slips() -> void:
	if not is_instance_valid(camp_dock) or camp_dock.conditions.is_empty():
		return
	var stamp_size := SeasonalSlipToast.stamp_size(false)
	var cond: Dictionary = camp_dock.conditions
	var day_num := int(cond.get("day", 1))
	var s_idx := clampi(int(cond.get("season", 0)), 0, 3)
	var w_idx := clampi(int(cond.get("weather", 0)), 0, camp_dock.Calendar.WEATHERS.size() - 1)
	var occ_id := String(cond.get("occasion_id", ""))
	var term_name := String(cond.get("solar_term_name", ""))
	var term_decor := String(camp_dock.Calendar.solar_term_at(day_num, s_idx).get("decor", ""))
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
		if occ_id == "caravan_market":
			return
		var occ_name := String(cond.get("occasion_name", ""))
		var occ_kind := String(cond.get("occasion_kind", "festival"))
		var fest_d: Dictionary = cond.get("festival", {})
		var ev_d: Dictionary = cond.get("special_event", {})
		var occ_col := Color(String(fest_d.get("color", ev_d.get("color", "9c3e2e"))))
		var bl_short := String(camp_dock.climate_blessing.get("short", ""))
		var occ_desc := String(fest_d.get("desc", ev_d.get("desc", "")))
		var night_occasions := ["summer_matsuri", "mid_autumn", "halloween", "christmas", "new_years_eve", "tanabata", "lantern_night", "bonfire_feast", "starlight_watch"]
		var show_min := 21.5 * 60.0 if occ_id in night_occasions else 10.5 * 60.0
		var fx_theme := "blossom" if occ_id == "hanami" else ("snow" if occ_id in ["christmas", "new_years_eve"] else ("meteors" if occ_id == "starlight_watch" else "default"))
		var scene_st := _build_showcase_scene_state(day_num, s_idx, 0 if occ_id in ["hanami", "mid_autumn", "starlight_watch"] else w_idx, show_min, occ_id if occ_kind == "festival" else "", occ_id if occ_kind != "festival" else "", term_decor)
		show_seasonal_slip(occ_name, occ_desc, AlmanacArt.occasion_stamp_texture(occ_id, true, stamp_size), occ_col, 5.5, {
			"category": GameText.interface("seasonal_slip_toast.category.festival" if occ_kind == "festival" else "seasonal_slip_toast.category.event"),
			"blessing": bl_short,
			"fx_theme": fx_theme,
			"scene_state": scene_st,
		})
		return
	if occ_id.is_empty():
		_last_slip_occ = ""

	# Priority 2: Major Solar Term first day (立春/春分/立夏/夏至/立秋/秋分/立冬/冬至)
	if bool(cond.get("solar_term_major", false)) and int(cond.get("solar_term_day", 0)) == 1 and term_name != _last_slip_term and not term_name.is_empty():
		_last_slip_term = term_name
		var season_accents: Array[Color] = [Color("9e4d5e"), Color("43684a"), Color("a05030"), Color("3d6278")]
		var season_fx: Array[String] = ["blossom", "fireflies", "default", "snow"]
		var t_hint := String(cond.get("solar_term_hint", ""))
		var t_phen := String(cond.get("solar_term_phenology", ""))
		var t_custom := String(cond.get("solar_term_custom", ""))
		var scene_st := _build_showcase_scene_state(day_num, s_idx, w_idx, 9.5 * 60.0, "", "", term_decor)
		show_seasonal_slip(term_name, t_phen if not t_phen.is_empty() else t_hint, AlmanacArt.solar_term_stamp_texture(s_idx, stamp_size), season_accents[s_idx], 5.5, {
			"category": GameText.interface("seasonal_slip_toast.category.term"),
			"tag": t_hint,
			"blessing": t_custom,
			"fx_theme": season_fx[s_idx],
			"scene_state": scene_st,
		})
		return
	_last_slip_term = term_name

	# Priority 2b: Multi-Day Synoptic Weather Spell Day-1 natural arrival
	var spell_id := String(cond.get("spell_id", ""))
	if not spell_id.is_empty() and int(cond.get("spell_day", 0)) == 1 and spell_id != _last_slip_spell:
		_last_slip_spell = spell_id
		var spell_d: Dictionary = cond.get("synoptic_spell", {})
		var sp_name := String(cond.get("spell_name", ""))
		var sp_dur := int(cond.get("spell_duration", 3))
		var sp_phase := String(cond.get("spell_phase", ""))
		var sp_bl: Dictionary = spell_d.get("blessing", {})
		var sp_short := String(sp_bl.get("short", ""))
		var sp_col := Color(String(spell_d.get("color", "5c7a8a")))
		var scene_st := _build_showcase_scene_state(day_num, s_idx, w_idx, 15.5 * 60.0, "", "", term_decor)
		show_seasonal_slip(sp_name, String(spell_d.get("desc", sp_phase)), AlmanacArt.spell_stamp_texture(spell_id, true, stamp_size), sp_col, 5.5, {
			"category": GameText.interface("seasonal_slip_toast.category.spell"),
			"tag": GameText.interface("seasonal_slip_toast.spell_days") % sp_dur,
			"blessing": sp_short,
			"fx_theme": "snow" if spell_id == "cold_snap" else "default",
			"scene_state": scene_st,
		})
		return
	if spell_id.is_empty():
		_last_slip_spell = ""

	# Priority 3: Rare visual phenomenon first arrival on this day
	const RARE_PHENOMS := ["blood_moon", "aurora", "double_rainbow", "rainbow", "meteors", "first_snow", "sunshower", "fireflies"]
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
					var p_col := Color("9c3e2e") if pid == "blood_moon" else (Color("2b7a68") if pid == "aurora" else (Color("43684a") if pid == "fireflies" else Color("3d6278")))
					var p_min := 22.5 * 60.0 if pid in ["meteors", "blood_moon", "fireflies", "aurora"] else (15.5 * 60.0 if pid in ["rainbow", "double_rainbow", "sunshower"] else 16.5 * 60.0)
					var p_w := 0 if pid in ["meteors", "blood_moon", "fireflies", "aurora"] else (15 if pid in ["rainbow", "double_rainbow", "sunshower"] else 4)
					var p_fx := "aurora" if pid == "aurora" else ("meteors" if pid == "meteors" else ("blood_moon" if pid == "blood_moon" else ("fireflies" if pid == "fireflies" else ("rainbow" if pid in ["rainbow", "double_rainbow", "sunshower"] else "snow"))))
					var bl_short := String(camp_dock.climate_blessing.get("short", ""))
					var scene_st := _build_showcase_scene_state(day_num, 3 if pid == "aurora" else s_idx, p_w, p_min, "", "", term_decor, pid)
					var stamp_tex := AlmanacArt.phenomenon_stamp_texture(pid, true, stamp_size)
					show_seasonal_slip(p_name, p_hint, stamp_tex, p_col, 5.5, {
						"category": GameText.interface("seasonal_slip_toast.category.phenomenon"),
						"blessing": bl_short,
						"fx_theme": p_fx,
						"scene_state": scene_st,
					})
					return

func _replay_codex_almanac_showcase(entry: Dictionary) -> void:
	if not is_instance_valid(camp_dock) or entry.is_empty():
		return
	var cat := String(entry.get("category", ""))
	var eid := String(entry.get("id", ""))
	var title := String(entry.get("name", ""))
	var subtitle := String(entry.get("lore", ""))
	var bl_short := String(entry.get("blessing_short", ""))
	var s_idx := clampi(int(entry.get("season_idx", 0)), 0, 3)
	var stamp_size := SeasonalSlipToast.stamp_size(false)
	var day_num := maxi(1, int(camp_dock.conditions.get("day", 1)))
	if cat == "phenomena":
		var p_col := Color("9c3e2e") if eid in ["blood_moon", "afterglow"] else (Color("2b7a68") if eid == "aurora" else (Color("43684a") if eid == "fireflies" else Color("3d6278")))
		var p_min := 22.5 * 60.0 if eid in ["meteors", "blood_moon", "full_moon", "fireflies", "aurora"] else (18.2 * 60.0 if eid == "afterglow" else (7.0 * 60.0 if eid in ["morning_mist", "hoarfrost"] else 15.5 * 60.0))
		var p_w := 0
		match eid:
			"first_snow": p_w = 4
			"thunderstorm": p_w = 5
			"morning_mist": p_w = 3
			"dense_fog": p_w = 13
			"hoarfrost": p_w = 14
			"sunshower", "rainbow", "double_rainbow": p_w = 15
			"sleet": p_w = 16
			"halo": p_w = 1
		var p_fx := "aurora" if eid == "aurora" else ("meteors" if eid == "meteors" else ("blood_moon" if eid == "blood_moon" else ("fireflies" if eid == "fireflies" else ("rainbow" if eid in ["rainbow", "double_rainbow", "sunshower"] else ("snow" if eid in ["first_snow", "sleet", "hoarfrost"] else "default")))))
		var scene_st := _build_showcase_scene_state(day_num, 3 if eid == "aurora" else s_idx, p_w, p_min, "", "", "", eid)
		if eid == "double_rainbow":
			scene_st["phenomena"]["rainbow"] = 1.0
		var stamp_tex := AlmanacArt.phenomenon_stamp_texture(eid, true, stamp_size)
		show_seasonal_slip(title, subtitle, stamp_tex, p_col, 6.0, {
			"category": GameText.interface("seasonal_slip_toast.category.phenomenon"),
			"blessing": bl_short,
			"fx_theme": p_fx,
			"scene_state": scene_st,
		})
	elif cat == "spells":
		var sp_col := Color(String(entry.get("accent_hex", "5c7a8a")))
		var sp_w := 22 if eid == "winter_blizzard" else (25 if eid == "spring_mist" else (27 if eid == "sultry_thunder" else (17 if eid == "rime_freeze" else (23 if eid == "plum_rain" else (9 if eid == "typhoon_transit" else (14 if eid == "autumn_chill" else 0))))))
		var scene_st := _build_showcase_scene_state(day_num, s_idx, sp_w, 15.0 * 60.0, "", "", "")
		show_seasonal_slip(title, subtitle, AlmanacArt.spell_stamp_texture(eid, true, stamp_size), sp_col, 6.0, {
			"category": GameText.interface("seasonal_slip_toast.category.spell"),
			"tag": GameText.interface("seasonal_slip_toast.spell_days") % int(entry.get("duration", 3)),
			"blessing": bl_short,
			"fx_theme": "snow" if eid in ["winter_blizzard", "rime_freeze"] else ("blossom" if eid == "sakura_blizzard" else "default"),
			"scene_state": scene_st,
		})
	elif cat == "occasions":
		var occ_kind := String(entry.get("kind", "festival"))
		var occ_col := Color(String(entry.get("accent_hex", "9c3e2e")))
		var night_occasions := ["summer_matsuri", "mid_autumn", "halloween", "christmas", "new_years_eve", "tanabata", "lantern_night", "bonfire_feast", "starlight_watch"]
		var show_min := 21.5 * 60.0 if eid in night_occasions else 10.5 * 60.0
		var fx_theme := "blossom" if eid == "hanami" else ("snow" if eid in ["christmas", "new_years_eve"] else ("meteors" if eid == "starlight_watch" else "default"))
		var scene_st := _build_showcase_scene_state(day_num, s_idx, 0, show_min, eid if occ_kind == "festival" else "", eid if occ_kind != "festival" else "", "")
		show_seasonal_slip(title, subtitle, AlmanacArt.occasion_stamp_texture(eid, true, stamp_size), occ_col, 6.0, {
			"category": GameText.interface("seasonal_slip_toast.category.festival" if occ_kind == "festival" else "seasonal_slip_toast.category.event"),
			"blessing": bl_short,
			"fx_theme": fx_theme,
			"scene_state": scene_st,
		})


func _display_conditions(_state: Dictionary) -> void:
	_sync_camp_page_environment(&"conditions")


func _dispatch_npc_interact(npc_id: String, verb: String) -> void:
	if npc_overlays != null and npc_overlays.handle_verb(npc_id, verb, presentation):
		return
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


func _display_camp_time(minute: int) -> void:
	_sync_audio_context()
	_camp_clock_text = "%02d:%02d" % [minute / 60, minute % 60]
	_sync_camp_page_environment(&"clock", minute)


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


func _build_achievement_panel() -> Node:
	achievement_page = load("res://scripts/views/codex/achievement_page.gd").new()
	achievement_page.name = "AchievementPage"
	achievement_page.theme = refs.management.theme
	achievement_page.visible = false
	pages.settings.get_parent().add_child(achievement_page)
	pages["achievements"] = achievement_page
	achievement_page.claim_requested.connect(func(id: String):
		action_requested.emit("claim_achievement", id))
	if achievement_page.has_signal("npc_interact_requested"):
		achievement_page.npc_interact_requested.connect(_dispatch_npc_interact)
	if achievement_page.has_signal("npc_codex_requested"):
		achievement_page.npc_codex_requested.connect(func(npc_id: String):
			open_codex_entry("neighbors", npc_id))
	if achievement_page.has_signal("npc_veranda_requested"):
		achievement_page.npc_veranda_requested.connect(_open_neighbor_from_dock)
	return achievement_page

func _build_codex_panel() -> Node:
	codex_page = load("res://scripts/views/codex/codex_page.gd").new()
	codex_page.name = "CodexPage"
	codex_page.theme = refs.management.theme
	codex_page.visible = false
	pages.settings.get_parent().add_child(codex_page)
	pages["codex"] = codex_page
	codex_page.roster_inspect_requested.connect(func(member_id: String):
		refs.search.text = ""
		_filter_roster(0)
		_select_hero(member_id)
		_navigate("roster"))
	if codex_page.has_signal("neighbor_visit_requested"):
		codex_page.neighbor_visit_requested.connect(_open_neighbor_from_dock)
	if codex_page.has_signal("neighbor_divorce_requested"):
		codex_page.neighbor_divorce_requested.connect(func(npc_id: String): _dispatch_npc_interact(npc_id, "divorce"))
	if codex_page.has_signal("expedition_stage_requested"):
		codex_page.expedition_stage_requested.connect(func(stage_id: String):
			_navigate("expedition")
			if expedition != null and not expedition.battle_running and not stage_id.is_empty():
				expedition.stage_location_requested.emit(stage_id))
	if codex_page.has_signal("bag_requested"):
		codex_page.bag_requested.connect(func(_item_id: String):
			_navigate("bag"))
	if codex_page.has_signal("shop_requested"):
		codex_page.shop_requested.connect(func(tab: String):
			if pages.has("camp") and pages.camp.has_method("open_shop_station"):
				_navigate("camp")
				pages.camp.open_shop_station(tab, true))
	if codex_page.has_signal("forge_requested"):
		codex_page.forge_requested.connect(func(st_key: String):
			_open_forge_station(st_key))
	if codex_page.has_signal("expedition_requested"):
		codex_page.expedition_requested.connect(func():
			_navigate("expedition"))
	if codex_page.has_signal("almanac_showcase_requested"):
		codex_page.almanac_showcase_requested.connect(_replay_codex_almanac_showcase)
	if codex_page.has_method("set_item_jumps"):
		codex_page.set_item_jumps({
			"bag": true,
			"shop": true,
			"forge": true,
			"expedition": true,
		})
	return codex_page

func open_codex_entry(volume: String, visual_id: String) -> void:
	if modal != null and modal.visible:
		return
	_navigate("codex")
	if codex_page != null:
		codex_page.open_entry(volume, visual_id)

func open_codex_almanac(sub_filter := "") -> void:
	if modal != null and modal.visible:
		return
	_navigate("codex")
	if codex_page != null:
		if codex_page.has_method("set_climate_chronicle"):
			codex_page.set_climate_chronicle(climate_chronicle)
		if codex_page.has_method("open_almanac_chronicle"):
			codex_page.open_almanac_chronicle(sub_filter)


func open_codex_items(item_id := "") -> void:
	if modal != null and modal.visible:
		return
	_navigate("codex")
	if codex_page != null and codex_page.has_method("open_item_codex"):
		codex_page.open_item_codex(item_id)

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

func _refresh_floating_reminders() -> void:
	if not floating_status.visible or presentation.is_empty():
		return
	var snapshot := presentation
	if _project_domains.is_valid() and not _domain_rev.is_empty():
		var extra := FloatingReminders.SNAPSHOT_DOMAINS.filter(func(domain): return domain not in SHELL_DOMAINS)
		if not extra.is_empty():
			var projection: Dictionary = _project_domains.call(extra)
			snapshot = presentation.merged(projection.snapshot, true)
	floating_status.present_reminders(snapshot)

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
	if modal.visible:
		return
	_navigate("forge")
	if pages.forge.has_method("open_station"):
		pages.forge.open_station(station_key, focus_member, target_mat)


func _toggle_navigate(key: String) -> void:
	if modal.visible or _services().pages.mount_page(key) == null:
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
			codex_page.close_detail()
			return
		_return_to_camp()
		return
	_navigate(key)

func _open_expedition_team_from_dock(team: int) -> void:
	if modal.visible:
		return
	expedition.view_team_from_camp(team)
	_navigate("expedition")


func _open_floating_reminder(reminder_id: String) -> void:
	if modal != null and modal.visible:
		return
	match reminder_id:
		"defeated":
			_open_expedition_team_from_dock(floating_status.first_failed_team())
		"achievements":
			_navigate("achievements")
		"expansion":
			var entering := not management_window.visible or active_page != "camp"
			_navigate("camp")
			if pages.has("camp") and pages.camp.has_method("open_drawer"):
				pages.camp.open_drawer("expansion", entering)
		"neighbors":
			var entering := not management_window.visible or active_page != "camp"
			_navigate("camp")
			if pages.has("camp") and pages.camp.has_method("open_drawer"):
				pages.camp.open_drawer("neighbors", entering)
		"metals":
			_open_storehouse_from_dock()
		"caravan":
			_navigate("shop")
		"bag":
			_navigate("bag")
		_:
			_navigate("camp")


func _play_floating_sound(kind: String) -> void:
	if not is_instance_valid(ui_audio) or not ui_sfx_enabled or window_mode.concealed:
		return
	match kind:
		"shoji_slide":
			ui_audio.play("shoji_slide", -20.0)
		"ema_hover":
			ui_audio.play("ema_hover", -23.0)
		"drawer_peek":
			ui_audio.play("page_flip", -25.0)
		"paper":
			ui_audio.play("paper", -21.0)
		_:
			ui_audio.play("wood", -21.0)

func _open_storehouse_from_dock() -> void:
	if modal.visible:
		return
	var already_in_store: bool = management_window.visible and active_page == "camp" and pages.has("camp") and (str(pages.camp.active_drawer) == "store" or str(pages.camp.get("_pending_room")) == "store")
	if already_in_store:
		_return_to_camp()
		return
	var entering_camp := not management_window.visible or active_page != "camp"
	_navigate("camp")
	if pages.has("camp") and pages.camp.has_method("open_drawer"):
		pages.camp.open_drawer("store", entering_camp)

func _open_forge_from_dock() -> void:
	if modal.visible:
		return
	var browser = refs.get("roster_browser")
	var already_in_forge: bool = management_window.visible and active_page == "roster" and is_instance_valid(browser) and browser.is_drawer_open() and browser.journal_tabs.current_tab == 1
	if already_in_forge:
		_return_to_camp()
		return
	# Ensure an owned member is selected before jumping into the Equipment ("装备") tab.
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
	if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers):
		var CampNpcs := preload("res://scripts/models/camp_npcs.gd")
		var greet := CampNpcs.contextual_line(npc_id, env, "greet", 0)
		camp_dock.villagers.show_speech_bubble(npc_id, greet, false)
	if not management_window.visible or active_page != "camp":
		_navigate("camp")
	pages.camp.open_neighbor(npc_id)

func show_npc_interaction_result(result: Dictionary) -> void:
	if bool(result.get("married_now", false)) and npc_overlays != null:
		npc_overlays.present_wedding(String(result.get("npc_id", "")), presentation)
	var env: Dictionary = camp_dock.villagers.current_env_context() if is_instance_valid(camp_dock) and is_instance_valid(camp_dock.villagers) else {}
	if pages.has("camp") and pages.camp.neighbors_panel != null:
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
				camp_dock.villagers.show_speech_bubble(String(guests[0]), GameText.interface("game_view.show_npc_interaction_result"), true)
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
	if modal.visible or _services().pages.mount_page(key) == null:
		return
	if window_mode.concealed:
		_set_concealed(false)
	var prev_page := active_page
	var page_changed := active_page != key or not management_window.visible
	active_page = key
	if page_changed:
		_services().bus.emit_page_navigated(prev_page, key)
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
	if not management_window.visible:
		_present_page(key)
	var registry := _services().pages
	registry.open_page(key, page_changed)
	_adapt_layout()
	window_mode.open_management(get_window(), management_window)
	_sync_audio_context()
	_apply_fps_cap()
	if page_changed:
		if not registry.play_page_open_sound(key) and ui_audio != null:
			ui_audio.play("paper", -17.0)
		if motion_feedback != null:
			motion_feedback.reveal(pages[key])
	refs.management_surface.grab_focus()
	registry.focus_page(key, page_changed)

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
	_services().pages.invalidate_page("roster")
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
	_services().pages.invalidate_page("roster")
	_refresh()
	if pages.has("roster") and pages.roster.hall_stage != null:
		pages.roster.hall_stage.focus_visual(selected_visual, animate_drawer)
	if refs.has("roster_browser") and refs.roster_browser.has_method("set_drawer_open"):
		refs.roster_browser.set_drawer_open(true, animate_drawer)

func _refresh() -> void:
	if presentation.is_empty() or not refs.has("gold"):
		return
	PagePresenter.refresh_status(self)
	if management_window.visible:
		_present_page(active_page)
	_animate_resource_changes()


func _present_page(key: String) -> void:
	var registry := _services().pages
	var frame := presentation
	var revisions := _domain_rev
	if _project_domains.is_valid() and not _domain_rev.is_empty():
		var extra := registry.snapshot_domains(key).filter(func(domain): return domain not in SHELL_DOMAINS)
		if not extra.is_empty():
			var projection: Dictionary = _project_domains.call(extra)
			frame = presentation.merged(projection.snapshot, true)
			revisions = projection.revisions
	registry.present_page(key, frame, revisions, {
		"camp_progress": camp_progress,
		"offline_reward": offline_reward,
		"restore_available": restore_available,
		"backup_info": backup_info,
		"save_status": save_status,
		"save_failed": save_failed,
	})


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
	pages.roster.refresh_roster(presentation)


func _keep_selection_visible() -> void:
	pages.roster.keep_selection_visible()


func _forge_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	if refs.has("roster_browser") and refs.roster_browser.portrait_view.stage.visible and refs.roster_browser.portrait_view.has_method("celebrate_action"):
		refs.roster_browser.portrait_view.celebrate_action()
	action_requested.emit("forge", str(visual_members[selected_visual]))

func _upgrade_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	if refs.has("roster_browser") and refs.roster_browser.portrait_view.stage.visible and refs.roster_browser.portrait_view.has_method("celebrate_action"):
		refs.roster_browser.portrait_view.celebrate_action()
	_perform("upgrade" if presentation.members[selected_hero].owned else "recruit")

func _perform(action: String) -> void:
	action_requested.emit(action, selected_hero)

func _party_offer(id: String, team: int) -> Dictionary:
	var member: Dictionary = presentation.members.get(id, {})
	var offers: Array = member.get("party_offers", [])
	if team >= 0 and team < offers.size():
		return offers[team]
	return member.get("actions", {}).get("party", {}) if team == 0 else {}
func show_modal(title: String, body: String, accept := "", callback := Callable(), cancel := false, receipt := false) -> void:
	GameModalController.show_modal(self, title, body, accept, callback, cancel, receipt)

func _close_modal() -> void:
	GameModalController.close_modal(self)

func _accept_modal() -> void:
	GameModalController.accept_modal(self)

func _show_menu() -> void:
	GameModalController.show_menu(self)

func show_offline() -> void:
	GameModalController.show_offline(self)

func _confirm_new_game() -> void:
	GameModalController.confirm_reset(self)

func _confirm_reset() -> void:
	GameModalController.confirm_reset(self)

func _prompt_export_save() -> void:
	GameModalController.prompt_export_save(self)

func _prompt_import_save() -> void:
	GameModalController.prompt_import_save(self)

func _confirm_restore() -> void:
	GameModalController.confirm_restore(self)


func prepare_session_reset() -> void:
	_services().pages.reset_all_sessions()


func reset_session() -> void:
	offline_reward = {}
	_services().pages.finish_session_reset(presentation)
	events.clear()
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
		UI.set_copy(refs.toast, value)
		refs.toast.show()
		refs.toast.get_node("MessageTimer").start()
	else:
		refs.toast.hide()

func set_save_status(text: String, failed: bool) -> void:
	save_status = text
	save_failed = failed
	if management_window.visible and active_page == "settings":
		_present_page("settings")

func apply_preferences(values: Dictionary) -> void:
	var environment: Variant = values.get("camp_environment", {})
	pages.settings.set_developer_mode(environment is Dictionary and environment.get("developer", false) == true)
	var thunder: Variant = values.get("thunder_enabled", true)
	refs.thunder.set_pressed_no_signal(thunder if thunder is bool else true)
	camp_dock.set_thunder_enabled(refs.thunder.button_pressed)
	var precip: Variant = values.get("precipitation_enabled", true)
	var precip_on: bool = precip if precip is bool else true
	if refs.has("precipitation"): refs.precipitation.set_pressed_no_signal(precip_on)
	camp_dock.set_precipitation_enabled(precip_on)
	var leaves: Variant = values.get("seasonal_particles_enabled", true)
	var leaves_on: bool = leaves if leaves is bool else true
	if refs.has("seasonal_particles"): refs.seasonal_particles.set_pressed_no_signal(leaves_on)
	camp_dock.set_seasonal_particles_enabled(leaves_on)
	var fdecor: Variant = values.get("festival_decor_enabled", true)
	var fdecor_on: bool = fdecor if fdecor is bool else true
	if refs.has("festival_decor"): refs.festival_decor.set_pressed_no_signal(fdecor_on)
	camp_dock.set_festival_decor_enabled(fdecor_on)
	if pages.has("camp") and pages.camp.has_method("set_festival_decor_enabled"):
		pages.camp.set_festival_decor_enabled(fdecor_on)
	var dl_mode := String(values.get("daylight_mode", "cycle"))
	camp_dock.set_daylight_mode(dl_mode)
	pages.settings.show_daylight_mode(camp_dock.daylight_mode)
	var bubbles_pref: Variant = values.get("villager_bubbles_enabled", true)
	villager_bubbles_enabled = bubbles_pref if bubbles_pref is bool else true
	if refs.has("villager_bubbles"): refs.villager_bubbles.set_pressed_no_signal(villager_bubbles_enabled)
	camp_dock.set_villager_bubbles_enabled(villager_bubbles_enabled)
	var sc_pref: Variant = values.get("start_compact", false)
	start_compact_enabled = sc_pref if sc_pref is bool else false
	if refs.has("start_compact"): refs.start_compact.set_pressed_no_signal(start_compact_enabled)
	var ambient_audio_pref: Variant = values.get("ambient_audio_enabled", true)
	var amb_on: bool = ambient_audio_pref if ambient_audio_pref is bool else true
	if refs.has("ambient_audio"):
		refs.ambient_audio.set_pressed_no_signal(amb_on)
	_apply_ambient_audio(amb_on)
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
	var sound_preferences := {
		"master_volume": master_volume,
		"ui_volume": int(values.get("ui_volume", 100)),
		"sfx_volume": int(values.get("sfx_volume", 100)),
		"ambient_volume": int(values.get("ambient_volume", 100)),
		"ui_sfx_enabled": ui_sfx_enabled,
		"ambient_audio_enabled": amb_on,
		"thunder_enabled": refs.thunder.button_pressed,
	}
	for key in ["bgm_volume", "battle_audio_enabled"]:
		if values.has(key): sound_preferences[key] = values[key]
	_services().audio.apply_preferences(sound_preferences)
	_show_audio_channels()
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
	var values := get_preferences()
	values["occasion_preview"] = [camp_dock.calendar.festival_override, camp_dock.calendar.event_override]
	preferences_changed.emit(values)

func _sync_portrait_playback() -> void:
	var enabled: bool = not refs.has("motion") or not refs.motion.button_pressed
	_services().pages.broadcast_motion(enabled)
	_sync_audio_context()

func get_preferences() -> Dictionary:
	var amb_enabled: bool = refs.ambient_audio.button_pressed if refs.has("ambient_audio") else camp_dock.ambient_audio_enabled
	var audio_prefs := _services().audio.export_preferences()
	return {
		"pinned": refs.pinned.button_pressed,
		"dock_pinned": refs.dock_pinned.button_pressed if refs.has("dock_pinned") else true,
		"start_compact": start_compact_enabled,
		"villager_bubbles_enabled": villager_bubbles_enabled,
		"daylight_mode": camp_dock.daylight_mode,
		"thunder_enabled": refs.thunder.button_pressed,
		"precipitation_enabled": refs.precipitation.button_pressed if refs.has("precipitation") else camp_dock.precipitation_enabled,
		"seasonal_particles_enabled": refs.seasonal_particles.button_pressed if refs.has("seasonal_particles") else camp_dock.seasonal_particles_enabled,
		"festival_decor_enabled": refs.festival_decor.button_pressed if refs.has("festival_decor") else camp_dock.festival_decor_enabled,
		"ambient_audio_enabled": amb_enabled,
		"reduce_motion": refs.motion.button_pressed,
		"dock_scale": window_mode.ui_scale,
		"fps_cap": fps_cap,
		"master_volume": master_volume,
		"ui_volume": int(audio_prefs.get("ui_volume", 100)),
		"sfx_volume": int(audio_prefs.get("sfx_volume", 100)),
		"ambient_volume": int(audio_prefs.get("ambient_volume", 100)),
		"battle_audio_enabled": audio_prefs.battle_audio_enabled,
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

func _handle_back_action(allow_close_window := true, from_keyboard := false) -> bool:
	if npc_overlays != null and npc_overlays.handle_escape():
		return true
	return _services().input.dispatch_back(allow_close_window, from_keyboard)


func _handle_page_shortcuts(event: InputEventKey, viewport: Viewport) -> bool:
	return management_window.visible and _services().pages.dispatch_shortcut(active_page, event, viewport)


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
		_handle_back_action(true, true)
		viewport.set_input_as_handled()
		return
	if modal.visible or router.is_text_input_focused(viewport):
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var target := InputActions.matched_page(event)
	if not target.is_empty():
		_navigate(target)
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
			show_modal(GameText.interface("game_view.handle_desktop_action"), GameText.interface("game_view.handle_desktop_action_2") % ProjectSettings.get_setting("application/config/version", "0.1"))
