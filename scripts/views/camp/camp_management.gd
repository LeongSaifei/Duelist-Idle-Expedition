extends Control
static var ROOM_TIPS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/camp_ui.json").data["camp_management.room_tips"])
const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const LobbyPresenter = preload("res://scripts/views/camp/camp_lobby_presenter.gd")
## Immersive Headquarters Courtyard & 5 Full-Bleed Skeuomorphic Interiors (1120x700):
## - Courtyard Overview (""): 5-tier synced procedural Storehouse / Main Hall / Tea Pavilion + Tea Veranda / Yorozuya Stall + bottom VerandaDock + visiting troupe heroes & patrolling neighbors
## - Main Hall ("expansion"): Courtyard spotlights HQ on left + wooden-roller washi scroll "本阵主殿" on right
## - Storehouse ("store"): Full-bleed 1120x700 Kura interior with 8 diegetic cargo bays + wooden tally plaques + "账簿" popover
## - Tea House ("visitors"): Full-bleed 1120x700 panoramic Tea House with standing PixelActor candidates + click-to-slide "招贤帖" drawer
## - Tea Veranda ("neighbors"): Full-bleed 1120x700 3-wing sliding-Shoji veranda + lacquer tea table (36 named neighbors & Lv.5 keepsakes)
## - Yorozuya Shop ("shop"): Embedded 1120x700 Yorozuya interior (daily / staples / sell / caravan stations + Osuzu CampNpcQuickMenu)
## - Unified top-left "庭院" return pass + top-right 5-room carved wooden icon charms ("库房 · 主殿 · 招贤 · 邻里 · 万屋")
## - Nested Esc / Right-Click handling & spatial shoji-screen transition animations respecting reduced motion

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal recruit_requested(hero_id: String)
signal inspect_requested(hero_id: String)
signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal npc_welcome_acknowledged(tier: int)
signal festival_ritual_requested(occasion_id: String)
signal forge_smelt_requested(mat_id: String)
signal hero_inspect_requested(member_id: String)
signal bag_item_use_requested(item_id: String)
signal sound_requested(kind: String)

const CampContract = preload("res://scripts/contracts/camp_contract.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const LevelBadge = preload("res://scripts/views/shared/level_badge.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const ProceduralBuildings = preload("res://scripts/views/camp/camp_buildings_procedural.gd")
const StorehouseStage = preload("res://scripts/views/camp/camp_storehouse_stage.gd")
const StorehouseBayContainer = preload("res://scripts/views/camp/storehouse_bay_container.gd")
const TeahouseStage = preload("res://scripts/views/camp/recruit_teahouse_stage.gd")
const RecruitDossier = preload("res://scripts/views/camp/camp_recruit_dossier.gd")
const ShopPageScene = preload("res://scenes/ui/pages/shop_page.tscn")
const CourtyardHeroes = preload("res://scripts/views/camp/camp_courtyard_heroes.gd")
const CraftButtons = preload("res://scripts/views/camp/camp_craft_buttons.gd")
const CampNpcPanel = preload("res://scripts/views/camp/camp_npc_panel.gd")
const CourtyardNeighbors = preload("res://scripts/views/camp/camp_courtyard_neighbors.gd")
const VenueNeighbors = preload("res://scripts/views/camp/camp_venue_neighbors.gd")
const WelcomeCeremony = preload("res://scripts/views/camp/camp_welcome_ceremony.gd")

const ROOM_ORDER := {"store": 0, "expansion": 1, "visitors": 2, "neighbors": 3, "shop": 4}
const MAIN_HALL_DRAWER_W := 396.0
const RECRUIT_DRAWER_W := 332.0

@onready var stage: Control = $Stage
@onready var art: Control = $Stage/Art
@onready var courtyard_visitors: Control = $Stage/CourtyardVisitors
@onready var hotspots: Control = $Stage/Hotspots
@onready var overview: Control = $Overview
@onready var veranda_dock: PanelContainer = $VerandaDock
@onready var expand_tab: Button = $VerandaDock/Bar/DockActions/ExpandTab
@onready var visitors_tab: Button = $VerandaDock/Bar/DockActions/VisitorsTab
@onready var store_tab: Button = $VerandaDock/Bar/DockActions/StoreTab
@onready var drawer: PanelContainer = $Drawer
@onready var drawer_title: Label = $Drawer/Body/DrawerHeader/DrawerTitle
@onready var drawer_close: Button = $Drawer/Body/DrawerHeader/DrawerClose
@onready var expansion_scroll: ScrollContainer = $Drawer/Body/ExpansionScroll
@onready var expansion: VBoxContainer = $Drawer/Body/ExpansionScroll/Expansion
@onready var capacity_grid: GridContainer = $Drawer/Body/ExpansionScroll/Expansion/Capacity
@onready var visitors_panel: VBoxContainer = $Drawer/Body/VisitorsPanel
@onready var visitor_status: Label = $Drawer/Body/VisitorsPanel/TopBar/Status
@onready var swap: Button = $Drawer/Body/VisitorsPanel/TopBar/Swap
@onready var visitors: VBoxContainer = $Drawer/Body/VisitorsPanel/VisitorsScroll/Rows
@onready var store_panel: VBoxContainer = $Drawer/Body/StorePanel
@onready var store_scroll: ScrollContainer = $Drawer/Body/StorePanel/Scroll
var materials: Container

signal room_changed
var active_drawer := "":
	set(value):
		if active_drawer != value:
			active_drawer = value
			room_changed.emit()
var selected_candidate_id := ""
var recruit_drawer_open := false
var ledger_open := false
var _caravan_active := false
var _caravan_offers_left := 0
var _seen_spoils_seq := 0
var _focused_smelt_mat := ""
var material_signature := ""
var cost_signature := ""
var visitor_stage_signature := ""
signal lobby_refresh_requested
var lobby_signature := ""
var lobby_audio: Node
var lobby_motion: Node
var motion_enabled := true
var last_transition_kind := ""
var transition_active := false

var _arranging := false
var _last_snapshot := {}
var _full_snapshot := {}
var _offline_reward := {}
var _can_expand := false
var _visitor_count := 0
var _recruit_invite_qty := 0
var invite_tea_btn: Button
var next_badge: HBoxContainer
var training_badge: HBoxContainer
var result_toast: PanelContainer
var result_label: Label
var result_timer: Timer
var _capacity_tweens: Array[Tween] = []
var _shift_tween: Tween
var _recruit_drawer_tween: Tween
var _recruit_drawer_t := 0.0
var _transition_tween: Tween
var _shoji_progress := 0.0
var _shoji_direction := 1
var _shoji_mode := ""
var _pending_room := ""

var backdrop: Control
var window_close_btn: Control
var character_library: RefCounted
var env_daylight := Vector3.ZERO
var env_season := 0
var env_mist := 0.0
var env_wind := 0.0
var env_minute := -1.0
var env_weather_id := 0
var env_rain := 0.0
var env_snow := 0.0
var env_snow_depth := 0.0
var env_wetness := 0.0
var env_storm := Vector3.ZERO
var env_moon_phase := 0.5
var env_phenomena := Vector4.ZERO
var env_celestial := Vector4(0.5, 0.72, 0.25, -0.5)
var env_frost := 0.0
var env_festival_id := ""
var env_event_id := ""
var env_term_decor := ""
var _progress_track: StyleBoxFlat
var _progress_fill: StyleBoxFlat
var _hotspot_buttons := {}
var _courtyard_expand_dot: Control
var _switcher_expand_dot: Control
var _courtyard_mithril_dot: Control
var _switcher_mithril_dot: Control
var _courtyard_neighbors_dot: Control
var _switcher_neighbors_dot: Control
var _courtyard_shop_dot: Control
var _switcher_shop_dot: Control
var _mithril_full := false
var _neighbors_attention := false
var _pending_store_focus := ""
var _pending_shop_station := ""
var _pending_neighbor_id := ""
var _roster_full := false
var _roster_can_recruit := false
var _scroll_hdr_col: VBoxContainer
var _scale_section_gap: Control
var _action_top_gap: Control
var veranda_water_clock: Control
var _veranda_frac := 0.0
var _veranda_splash := 0.0
var _veranda_splash_tween: Tween
var _veranda_elapsed := 0.0
var _veranda_yield_hovered := false
var _scroll_stamp_overlay: Control
var _scroll_stamp_alpha := 0.0

# Full-bleed sub-view controls & minimalist top wooden navigation
var room_top_bar: HBoxContainer
var back_to_courtyard_btn: Button
var ledger_btn: Button
var roster_cap_plaque: PanelContainer
var roster_cap_label: Label
var roster_cap_arrow: Label
var room_switcher: HBoxContainer
var room_switch_buttons := {} # "store" | "expansion" | "visitors" | "neighbors" | "shop" -> Button
var neighbors_panel: CampNpcPanel
var shop_panel: Control
var courtyard_neighbors: CourtyardNeighbors
var courtyard_heroes: CourtyardHeroes
var storehouse_neighbors: VenueNeighbors
var teahouse_neighbors: VenueNeighbors
var welcome_ceremony: WelcomeCeremony
var _acked_welcome_tiers: Dictionary = {}
var _last_npc_env: Dictionary = {}
var neighbors_tab: Button

# Main Hall dark-walnut drawer chrome
var main_hall_gold_rate: Label
var main_hall_wood_rate: Label
var preview_bar: HBoxContainer
var preview_current_btn: Button
var preview_next_btn: Button

# Full-bleed Kura Storehouse controls
var storehouse_view: Control
var storehouse_stage: StorehouseStage
var gold_plaque: PanelContainer
var ledger_dismiss: Control
var ledger_popover: PanelContainer
var ledger_body: VBoxContainer
var ledger_summary_label: Label
var ledger_entries_box: VBoxContainer
var ledger_caravan_link: Button

# Full-bleed Tea House controls
var teahouse_view: Control
var teahouse_stage: TeahouseStage
var recruit_drawer_slot: Control
var recruit_dossier: RecruitDossier

# Spatial transition overlay
var transition_veil: Control

const SKY_IVORY := Color("fbf3e1")
const SKY_SHADOW := Color("16110cc8")
const ESTATE_IVORY := Color("34291f")
const ESTATE_SAND := Color("5e4e3d")
const ESTATE_MUTED := Color("756552")
const ESTATE_GOLD := Color("8d5424")
const ESTATE_ALERT := Color("b03f2c")
const ESTATE_SHADOW := Color("16110cc8")
const WOOD_IVORY := Color("fbf1dc")
const WOOD_WARM := Color("d6c19e")

func _ready() -> void:
	visitors.add_theme_constant_override("separation", 12)
	swap.pressed.connect(lobby_refresh_requested.emit)
	# 1. Authentic Edge-to-Edge Wide-Plank Cedar Veranda (广缘实木檐廊) + Sculpted Bamboo Water-Clock (竹筒水漏)
	var veranda_box := StyleBoxEmpty.new()
	veranda_box.content_margin_left = 18.0
	veranda_box.content_margin_right = 18.0
	veranda_box.content_margin_top = 8.0
	veranda_box.content_margin_bottom = 8.0
	veranda_dock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	veranda_dock.add_theme_stylebox_override("panel", veranda_box)
	veranda_dock.draw.connect(_draw_veranda_deck)
	$VerandaDock/Bar/DockActions.visible = false

	var veranda_right_spacer := Control.new()
	veranda_right_spacer.name = "RightSpacer"
	veranda_right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	veranda_right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$VerandaDock/Bar.add_child(veranda_right_spacer)

	# Mount sculpted diegetic Bamboo Water-Clock (竹筒水漏) onto the right half of the cedar veranda!
	veranda_water_clock = Control.new()
	veranda_water_clock.name = "BambooWaterClock"
	veranda_water_clock.custom_minimum_size = Vector2(240, 40)
	veranda_water_clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	veranda_water_clock.mouse_filter = Control.MOUSE_FILTER_STOP
	veranda_water_clock.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	veranda_water_clock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	veranda_water_clock.draw.connect(_draw_veranda_water_clock)
	veranda_water_clock.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_trigger_water_clock_splash())
	$VerandaDock/Bar.add_child(veranda_water_clock)

	# Interactive left yield inset on the cedar veranda: click to step straight into Kura Storehouse!
	var income_box: Control = overview.get_node("Income")
	income_box.mouse_filter = Control.MOUSE_FILTER_STOP
	income_box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	income_box.tooltip_text = GameText.tooltips("camp_management.ready.income_box")
	for child in income_box.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	income_box.mouse_entered.connect(func():
		_veranda_yield_hovered = true
		veranda_dock.queue_redraw())
	income_box.mouse_exited.connect(func():
		_veranda_yield_hovered = false
		veranda_dock.queue_redraw())
	income_box.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and active_drawer.is_empty():
			sound_requested.emit("wood")
			open_drawer("store"))

	# 2. Restyle Main Hall Right Drawer into Wooden-Roller Washi Scroll ("木轴普请卷轴") + Square Vermilion Seal!
	_build_main_hall_wood_drawer()

	# 3. Build Full-Bleed 1120x700 Kura Storehouse Interior + Diegetic Bay Tally Plaques + Ledger Popover
	_build_storehouse_interior()

	# 4. Build Full-Bleed 1120x700 Japanese Tea House Interior + Click-to-Slide Lacquer Folding Dossier
	_build_teahouse_interior()

	# 4b. Build Full-Bleed 1120x700 「邻里茶话」 Camp Neighbors Interaction Room
	_build_neighbors_interior()

	# 4b2. Build Default Standalone 5th Sub-Room 「万屋商铺」 (rebound to pages.shop by GameView)
	_build_shop_interior()

	# 4c. Build On-Demand Cross-System Hub Bridges (Visiting Heroes)
	_build_hub_bridges()

	# 5. Build Minimalist Top Wooden Navigation Bar (top-left "庭院" + room action, top-right "库房·主殿·招贤·邻里")
	_build_room_top_bar()

	# 6. Main Hall "现貌 / 蓝图" wooden mortise toggle beneath HQ
	_build_preview_bar()

	# 7. Spatial Shoji-Screen Transition Veil (drawn above all rooms during transitions, invisible at rest)
	transition_veil = Control.new()
	transition_veil.name = "ShojiTransitionVeil"
	transition_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	transition_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_veil.visible = false
	transition_veil.draw.connect(_draw_transition_veil)
	add_child(transition_veil)

	# Main Hall stage interaction: click building/blueprint to flip 现貌 ↔ 蓝图; click empty sky/ground to return to Courtyard!
	stage.gui_input.connect(_on_stage_gui_input)

	# Keep hidden veranda tab signals connected cleanly for any legacy/keyboard bindings.
	expand_tab.pressed.connect(func(): toggle_drawer("expansion"))
	visitors_tab.pressed.connect(func(): toggle_drawer("visitors"))
	store_tab.pressed.connect(func(): toggle_drawer("store"))
	if has_node("VerandaDock/Bar/DockActions"):
		neighbors_tab = Button.new()
		neighbors_tab.name = "NeighborsTab"
		neighbors_tab.text = GameText.camp_ui("camp_management.ready.neighbors_tab_text")
		neighbors_tab.toggle_mode = true
		neighbors_tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		neighbors_tab.set_meta("ui_custom_audio", true)
		neighbors_tab.pressed.connect(func():
			sound_requested.emit("wood")
			toggle_drawer("neighbors"))
		$VerandaDock/Bar/DockActions.add_child(neighbors_tab)

	# Keep scene ProgressBar updated under the hood, visually replaced by the bamboo water-clock on the cedar veranda!
	var progress_bar: ProgressBar = overview.get_node("CampProgress")
	progress_bar.visible = false

	# Centered dark-walnut wooden toast plaque above the headquarters building on expansion.
	result_toast = PanelContainer.new()
	result_toast.name = "UpgradeResultToast"
	result_toast.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	result_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_toast.add_theme_stylebox_override("panel", UI.padded_ornament("3b291cf2", "966e46", 14.0, 5.0, "panel", false, "wood_plaque"))
	result_toast.hide()
	art.add_child(result_toast)

	result_label = Label.new()
	result_label.name = "UpgradeResult"
	result_label.theme_type_variation = "SectionLabel"
	result_label.add_theme_font_size_override("font_size", 13)
	result_label.add_theme_color_override("font_color", WOOD_IVORY)
	result_label.add_theme_color_override("font_shadow_color", ESTATE_SHADOW)
	result_label.add_theme_constant_override("shadow_offset_y", 1)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_label.hide()
	result_label.visibility_changed.connect(func():
		if is_instance_valid(result_toast):
			result_toast.visible = result_label.visible
			if result_label.visible:
				_layout_stage_objects.call_deferred())
	result_toast.add_child(result_label)
	result_timer = Timer.new()
	result_timer.one_shot = true
	result_timer.wait_time = 3.2
	add_child(result_timer)
	result_timer.timeout.connect(func():
		result_label.hide()
		if is_instance_valid(result_toast):
			result_toast.hide())

	for label in [overview.get_node("CampIncome"), overview.get_node("CampTimer"), expansion.get_node("Benefit")]:
		label.mouse_filter = Control.MOUSE_FILTER_PASS

	_build_courtyard_hotspots()
	_apply_courtyard_text_theme()
	_sync_dock_buttons()
	visibility_changed.connect(_on_visibility_changed)
	resized.connect(_arrange)
	art.resized.connect(_on_art_resized)
	_arrange.call_deferred()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree() and transition_active:
		var target := _pending_room
		if _transition_tween != null:
			_transition_tween.kill()
			_transition_tween = null
		transition_active = false
		_pending_room = ""
		if transition_veil != null:
			transition_veil.visible = false
		stage.scale = Vector2.ONE
		stage.pivot_offset = Vector2.ZERO
		_apply_room_state(target, active_drawer, false)


func _build_main_hall_wood_drawer() -> void:
	CampManagementInteriors._build_main_hall_wood_drawer(self)


func _build_storehouse_interior() -> void:
	CampManagementInteriors._build_storehouse_interior(self)


func _build_teahouse_interior() -> void:
	CampManagementInteriors._build_teahouse_interior(self)


func _build_neighbors_interior() -> void:
	CampManagementInteriors._build_neighbors_interior(self)


func _build_shop_interior() -> void:
	CampManagementInteriors._build_shop_interior(self)


func bind_shop_panel(panel: Control) -> void:
	if panel == null:
		return
	if shop_panel != null and shop_panel != panel and is_instance_valid(shop_panel):
		if shop_panel.get_parent() == self:
			remove_child(shop_panel)
		shop_panel.queue_free()
	shop_panel = panel
	if shop_panel.get_parent() != self:
		if shop_panel.get_parent() != null:
			shop_panel.reparent(self, false)
		else:
			add_child(shop_panel)
	shop_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_panel.offset_left = 0.0
	shop_panel.offset_top = 0.0
	shop_panel.offset_right = 0.0
	shop_panel.offset_bottom = 0.0
	shop_panel.visible = active_drawer == "shop"
	if shop_panel.has_method("set_embedded_in_camp"):
		shop_panel.set_embedded_in_camp(true)
	if is_instance_valid(room_top_bar):
		move_child(shop_panel, room_top_bar.get_index())
	if not _full_snapshot.is_empty() and shop_panel.has_method("present"):
		shop_panel.present(_full_snapshot)


func open_shop_station(station_key := "", instant := false) -> void:
	_pending_shop_station = station_key
	if _effective_room() == "shop" and not transition_active:
		if shop_panel != null and not station_key.is_empty() and shop_panel.has_method("open_station"):
			_pending_shop_station = ""
			shop_panel.open_station(station_key)
		return
	open_drawer("shop", instant)
	if not transition_active and active_drawer == "shop" and not _pending_shop_station.is_empty():
		var st := _pending_shop_station
		_pending_shop_station = ""
		if shop_panel != null and shop_panel.has_method("open_station"):
			shop_panel.open_station(st)


func _build_hub_bridges() -> void:
	# Visiting idle troupe heroes on the courtyard gravel (1..2 recruited heroes)
	courtyard_heroes = CourtyardHeroes.new()
	courtyard_heroes.hero_inspect_requested.connect(func(member_id: String):
		hero_inspect_requested.emit(member_id))
	courtyard_heroes.sound_requested.connect(func(kind: String):
		sound_requested.emit(kind))
	stage.add_child(courtyard_heroes)
	if is_instance_valid(hotspots):
		stage.move_child(courtyard_heroes, hotspots.get_index())


func open_neighbor(npc_id: String, instant := true) -> void:
	_pending_neighbor_id = npc_id
	if _effective_room() == "neighbors" and not transition_active:
		_pending_neighbor_id = ""
		if neighbors_panel != null and not npc_id.is_empty():
			neighbors_panel.select_npc(npc_id, not instant)
		return
	open_drawer("neighbors", instant)
	if not transition_active and active_drawer == "neighbors" and not _pending_neighbor_id.is_empty():
		var target_id := _pending_neighbor_id
		_pending_neighbor_id = ""
		if neighbors_panel != null:
			neighbors_panel.select_npc(target_id, not instant)


func apply_npc_feedback(result: Dictionary) -> void:
	if neighbors_panel != null:
		neighbors_panel.apply_interaction_feedback(result)
	if courtyard_neighbors != null and courtyard_neighbors.visible:
		courtyard_neighbors.apply_venue_feedback(result)
	if storehouse_neighbors != null and storehouse_view != null and storehouse_view.visible:
		storehouse_neighbors.apply_venue_feedback(result)
	if teahouse_neighbors != null and teahouse_view != null and teahouse_view.visible:
		teahouse_neighbors.apply_venue_feedback(result)


func _build_room_top_bar() -> void:
	CampManagementInteriors._build_room_top_bar(self)


func _create_vermilion_dot(node_name: String) -> Control:
	return CampManagementInteriors._create_vermilion_dot(self, node_name)


func _create_azure_dot(node_name: String) -> Control:
	return CampManagementInteriors._create_azure_dot(self, node_name)


func _create_amber_dot(node_name: String) -> Control:
	return CampManagementInteriors._create_amber_dot(self, node_name)


func _build_preview_bar() -> void:
	CampManagementInteriors._build_preview_bar(self)


func _create_wood_nav_button(node_name: String, label_text: String, tip: String) -> Button:
	return CampManagementInteriors._create_wood_nav_button(self, node_name, label_text, tip)


func _style_wood_plaque_button(btn: Button, active := false) -> void:
	CampManagementInteriors._style_wood_plaque_button(self, btn, active)


func _build_courtyard_hotspots() -> void:
	CampManagementInteriors._build_courtyard_hotspots(self)


func _has_next_hall_tier() -> bool:
	var lvl := maxi(1, int(art.level)) if art != null else 1
	return ProceduralBuildings.stage_tier(lvl) < 4


func _set_hall_preview_target(lvl: int) -> int:
	return ProceduralBuildings.next_tier_level(lvl)


func _main_hall_interactive_rect() -> Rect2:
	if art == null:
		return Rect2()
	if bool(art.blueprint_active):
		return art.blueprint_mat_rect()
	var hr: Rect2 = art.house_rect()
	return hr.grow(16.0)


func _on_stage_gui_input(event: InputEvent) -> void:
	if active_drawer.is_empty():
		if art == null:
			return
		if event is InputEventMouseMotion:
			var mm0 := event as InputEventMouseMotion
			var over_hero: bool = courtyard_heroes != null and courtyard_heroes.visible and bool(courtyard_heroes.handle_motion(mm0.position))
			var prop0: String = "" if over_hero else art.hit_courtyard_prop(mm0.position)
			art.set_hovered_prop(prop0)
			stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (over_hero or not prop0.is_empty()) else Control.CURSOR_ARROW
			if prop0 == "festival_ritual":
				var hub_t: Dictionary = _full_snapshot.get("camp_hub", {})
				var r_rew := String(hub_t.get("ritual_reward_text", ""))
				var verb := String(hub_t.get("ritual_verb", GameText.tooltips("camp_management.on_stage_gui_input.stage_2")))
				var reward_hint := verb
				if not bool(hub_t.get("ritual_claimed", false)) and not r_rew.is_empty():
					reward_hint = GameText.tooltips("camp_management.stage.format", true) % [verb, ResourceTooltip.mark_amounts(r_rew)]
				ResourceTooltip.assign(stage, reward_hint)
			else:
				ResourceTooltip.assign(stage, "")
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mb0 := event as InputEventMouseButton
			if courtyard_heroes != null and courtyard_heroes.visible and courtyard_heroes.handle_click(mb0.position):
				return
			if courtyard_heroes != null:
				courtyard_heroes.dismiss_bubble()
			var prop_hit: String = art.hit_courtyard_prop(mb0.position)
			if prop_hit == "festival_ritual":
				var hub_d: Dictionary = _full_snapshot.get("camp_hub", {})
				var oc_id := String(hub_d.get("ritual_id", ""))
				art.trigger_ritual_celebration(oc_id)
				sound_requested.emit("ritual_bells")
				if not oc_id.is_empty() and not bool(hub_d.get("ritual_claimed", false)):
					festival_ritual_requested.emit(oc_id)
				elif not oc_id.is_empty():
					show_notice(GameText.camp_ui("camp_management.on_stage_gui_input") % String(hub_d.get("ritual_title", GameText.camp_ui("camp_management.on_stage_gui_input_2"))))
				return
			if not prop_hit.is_empty():
				art.trigger_courtyard_prop(prop_hit)
				sound_requested.emit("water" if prop_hit == "tsukubai" else "stone_lantern")
		return
	if active_drawer != "expansion":
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not active_drawer.is_empty():
			open_drawer("")
		return
	var has_next := _has_next_hall_tier()
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var over_hall := _main_hall_interactive_rect().has_point(mm.position)
		stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (over_hall and has_next) else Control.CURSOR_ARROW
		stage.tooltip_text = (GameText.tooltips("camp_management.on_stage_gui_input.stage_3") if bool(art.blueprint_active) else GameText.tooltips("camp_management.on_stage_gui_input.stage_4")) if (over_hall and has_next) else ""
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mb := event as InputEventMouseButton
		if _main_hall_interactive_rect().has_point(mb.position):
			if has_next:
				_set_hall_preview(not bool(art.blueprint_active))
			return
		open_drawer("")


func _trigger_water_clock_splash() -> void:
	sound_requested.emit("wood")
	_veranda_splash = 1.0
	if is_instance_valid(veranda_water_clock):
		veranda_water_clock.queue_redraw()
	if not motion_enabled or not is_visible_in_tree():
		return
	if _veranda_splash_tween != null:
		_veranda_splash_tween.kill()
	_veranda_splash_tween = TweenSlots.restart_tween(self, &"veranda_splash_tween").set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_veranda_splash_tween.tween_method(func(v: float):
		_veranda_splash = v
		if is_instance_valid(veranda_water_clock):
			veranda_water_clock.queue_redraw(), 1.0, 0.0, 0.55)


func _input(event: InputEvent) -> void:
	var win := get_window()
	if not is_visible_in_tree() or (win != null and not win.visible):
		return
	# Universal Right-Click = Contextual 1-level Back (closes courtyard QuickMenu/Hero bubble/popover/dossier or cancels transition, then returns to Courtyard!)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if handle_escape():
				get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
			return
		if transition_active:
			return
		var focused := get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return
		# Q / W / E spatial Courtyard entry & Q / E directional room cycling ("库房 ↔ 主殿 ↔ 招贤")
		if active_drawer.is_empty() and (key.keycode == KEY_W or key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
			sound_requested.emit("wood")
			open_drawer("expansion")
			get_viewport().set_input_as_handled()
			return
		if key.keycode == KEY_Q or key.keycode == KEY_E:
			var step := -1 if key.keycode == KEY_Q else 1
			var order: Array = CampContract.VALID_ROOMS
			var target: String
			if active_drawer.is_empty():
				target = "store" if step < 0 else "visitors"
			else:
				var idx := order.find(active_drawer)
				target = String(order[posmod(idx + step, order.size())])
			sound_requested.emit("wood")
			open_drawer(target)
			get_viewport().set_input_as_handled()
			return
		# Storehouse Tab shortcut: toggle Ledger Popover ("库房账簿"), mirroring Main Hall Tab -> Blueprint!
		if active_drawer == "store" and key.keycode == KEY_TAB:
			sound_requested.emit("paper")
			set_ledger_open(not ledger_open)
			get_viewport().set_input_as_handled()
			return
		# Main Hall restrained shortcuts: Tab flips Blueprint ↔ Live Hall; Enter stamps Expansion!
		if active_drawer == "expansion":
			if key.keycode == KEY_TAB and _has_next_hall_tier():
				_set_hall_preview(not bool(art.blueprint_active))
				get_viewport().set_input_as_handled()
				return
			if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				var upgrade_btn: Button = expansion.get_node_or_null("CampUpgrade")
				if upgrade_btn != null and upgrade_btn.visible and not upgrade_btn.disabled:
					upgrade_btn.pressed.emit()
					get_viewport().set_input_as_handled()
					return
		# Tea House keyboard comparison loop: R rerolls batch, ←/→ or A/D flips candidates, Enter stamps recruitment!
		if active_drawer == "visitors":
			if key.keycode == KEY_R and swap != null and swap.visible and not swap.disabled:
				swap.pressed.emit()
				get_viewport().set_input_as_handled()
				return
			if teahouse_stage != null and teahouse_stage.candidate_count() > 0:
				if key.keycode == KEY_LEFT or key.keycode == KEY_A or key.keycode == KEY_RIGHT or key.keycode == KEY_D:
					var dir := -1 if (key.keycode == KEY_LEFT or key.keycode == KEY_A) else 1
					if step_teahouse_candidate(dir):
						get_viewport().set_input_as_handled()
					return
				if (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and recruit_drawer_open and recruit_dossier != null and not recruit_dossier._recruit_btn.disabled and not recruit_dossier.is_full_redirect():
					recruit_dossier._recruit_btn.pressed.emit()
					get_viewport().set_input_as_handled()
					return
		# Neighbors Tea Veranda keyboard stepping: ←/→ or A/D slides physical Shoji doors between wings (or steps neighbors when table is open)!
		if active_drawer == "neighbors" and neighbors_panel != null:
			if key.keycode == KEY_LEFT or key.keycode == KEY_A or key.keycode == KEY_RIGHT or key.keycode == KEY_D:
				var dir := -1 if (key.keycode == KEY_LEFT or key.keycode == KEY_A) else 1
				var handled := neighbors_panel.step_neighbor(dir) if neighbors_panel.dossier_open else neighbors_panel.step_wing(dir)
				if handled:
					get_viewport().set_input_as_handled()
				return
		# Yorozuya Shop keyboard stepping: ←/→ or A/D steps merchant workstations identically to Tea House & Neighbors!
		if active_drawer == "shop" and shop_panel != null:
			if key.keycode == KEY_LEFT or key.keycode == KEY_A or key.keycode == KEY_RIGHT or key.keycode == KEY_D:
				var dir := -1 if (key.keycode == KEY_LEFT or key.keycode == KEY_A) else 1
				if shop_panel.has_method("step_station") and shop_panel.step_station(dir):
					get_viewport().set_input_as_handled()
				return


func step_teahouse_candidate(dir: int) -> bool:
	if active_drawer != "visitors" or teahouse_stage == null or teahouse_stage.candidate_count() <= 0:
		return false
	var list: Array = teahouse_stage.candidates
	var cur := -1
	for i in list.size():
		if String(list[i].id) == selected_candidate_id:
			cur = i
			break
	var next_i := (0 if dir > 0 else list.size() - 1) if cur < 0 else posmod(cur + dir, list.size())
	sound_requested.emit("wood")
	select_candidate(String(list[next_i].id), true)
	return true


func _jump_to_storehouse_bay(res_id: String) -> void:
	_pending_store_focus = res_id
	sound_requested.emit("wood")
	open_drawer("store")


func _set_hall_preview(show_blueprint: bool) -> void:
	if art == null:
		return
	var lvl := maxi(1, int(art.level))
	var active := show_blueprint and _has_next_hall_tier()
	art.blueprint_active = active
	art.set_preview_level(_set_hall_preview_target(lvl) if active else 0)
	_sync_preview_pills()
	sound_requested.emit("paper")


func _sync_preview_pills() -> void:
	if preview_current_btn == null or preview_next_btn == null:
		return
	var has_next := _has_next_hall_tier()
	var is_bp := art != null and bool(art.blueprint_active) and has_next
	if preview_bar != null:
		preview_bar.visible = active_drawer == "expansion" and has_next
	preview_current_btn.visible = false
	preview_next_btn.visible = has_next
	preview_next_btn.text = GameText.camp_ui("camp_management.sync_preview_pills.preview_next_btn_text") if is_bp else GameText.camp_ui("camp_management.sync_preview_pills.preview_next_btn_text_2")
	preview_next_btn.tooltip_text = GameText.tooltips("camp_management.sync_preview_pills.preview_next_btn") if is_bp else GameText.tooltips("camp_management.sync_preview_pills.preview_next_btn_2")
	_style_wood_plaque_button(preview_next_btn, is_bp)


func _on_shelf_selected(res_id: String) -> void:
	if storehouse_stage != null and storehouse_stage.is_bay_inactive(res_id):
		_focused_smelt_mat = ""
		sound_requested.emit("paper")
		open_drawer("visitors")
		return
	_focused_smelt_mat = res_id if res_id in ["wood", "iron", "hide", "dust", "ash", "amber"] else ""
	var shelf_sounds := {"gold": "coin_spill", "iron": "ingot_clink", "metal": "ingot_clink", "hide": "hide_fold", "ash": "powder_shift", "dust": "powder_shift", "amber": "amber_tap"}
	sound_requested.emit(shelf_sounds.get(res_id, "wood"))
	if storehouse_stage != null:
		storehouse_stage.jostle_bay(res_id)
	if res_id == "gold" and gold_plaque != null:
		gold_plaque.grab_focus()
		return
	if materials == null:
		return
	var node: Control = materials.get_node_or_null(res_id)
	if node != null:
		node.grab_focus()


func set_character_library(source: RefCounted) -> void:
	character_library = source
	if recruit_dossier != null:
		recruit_dossier.set_character_library(source)
	if teahouse_stage != null:
		teahouse_stage.set_character_library(source)
	if courtyard_heroes != null:
		courtyard_heroes.set_character_library(source)
		if not _full_snapshot.is_empty():
			courtyard_heroes.present(_full_snapshot.get("camp_hub", {}).get("idle_heroes", []))


func bind_backdrop(node: Control) -> void:
	backdrop = node
	if backdrop != null:
		backdrop.set_environment(env_daylight, env_season, env_mist, env_rain, env_snow, env_snow_depth, env_wetness, env_storm, env_wind, env_moon_phase, env_phenomena, env_celestial, env_frost)
		if backdrop.has_method("set_occasion"):
			backdrop.set_occasion(env_festival_id, env_event_id, env_term_decor)
		backdrop.set_motion_enabled(motion_enabled)
		_sync_backdrop_horizon.call_deferred()


func set_occasion(new_fest: String, new_ev: String, new_term_decor: String) -> void:
	env_festival_id = new_fest
	env_event_id = new_ev
	env_term_decor = new_term_decor
	if backdrop != null and backdrop.has_method("set_occasion"):
		backdrop.set_occasion(env_festival_id, env_event_id, env_term_decor)
	if neighbors_panel != null:
		var occ := env_festival_id if not env_festival_id.is_empty() else env_event_id
		var wmode := "light_snow" if env_snow > 0.1 else ("rain" if env_rain > 0.1 else "clear")
		var phase := "late_night" if env_daylight.x >= 0.56 else ("evening" if env_daylight.y >= 0.24 else "day")
		neighbors_panel.set_environment(env_daylight, {"weather_mode": wmode, "phase": phase, "occasion": occ}, env_season)


func bind_window_chrome(close_btn: Control) -> void:
	window_close_btn = close_btn
	_sync_window_chrome()


func set_offline_reward(reward: Dictionary) -> void:
	_offline_reward = reward.duplicate(true)
	_refresh_ledger_popover()


func set_environment(new_daylight: Vector3, new_season: int, new_mist := 0.0, new_wind := 0.0, new_minute := -1.0, new_weather_id := -1, new_rain := -1.0, new_snow := -1.0, new_snow_depth := -1.0, new_wetness := -1.0, new_storm := Vector3(-1, -1, -1), new_moon_phase := -1.0, new_phenomena := Vector4(-1, -1, -1, -1), new_celestial := Vector4(-9, -9, -9, -9), new_frost := -1.0) -> void:
	env_daylight = new_daylight
	env_season = clampi(new_season, 0, 3)
	env_mist = clampf(new_mist, 0.0, 2.0)
	env_wind = new_wind
	if new_moon_phase >= 0.0:
		env_moon_phase = fposmod(new_moon_phase, 1.0)
	if new_phenomena.x >= 0.0:
		env_phenomena = new_phenomena
	if new_celestial.x > -5.0:
		env_celestial = new_celestial
	if new_frost >= 0.0:
		env_frost = clampf(new_frost, 0.0, 1.0)
	if new_minute >= 0.0:
		env_minute = new_minute
	if new_weather_id >= 0:
		env_weather_id = new_weather_id
	if new_rain >= 0.0:
		env_rain = new_rain
	if new_snow >= 0.0:
		env_snow = new_snow
	if new_snow_depth >= 0.0:
		env_snow_depth = new_snow_depth
	if new_wetness >= 0.0:
		env_wetness = new_wetness
	if new_storm.x >= 0.0:
		env_storm = new_storm
	if not is_node_ready():
		return
	var lvl := maxi(1, int(art.level)) if art != null else 1
	if art != null and art.has_method("set_environment"):
		art.set_environment(env_daylight, env_season, env_wind, env_minute, env_weather_id, env_rain, env_snow, env_storm)
	if storehouse_stage != null:
		storehouse_stage.set_environment(env_daylight, env_season, lvl)
	if teahouse_stage != null:
		teahouse_stage.set_environment(env_daylight, env_season, lvl)
	if shop_panel != null and shop_panel.has_method("set_environment"):
		shop_panel.set_environment(env_daylight, env_season, env_moon_phase)
	if backdrop != null:
		backdrop.set_environment(env_daylight, env_season, env_mist, env_rain, env_snow, env_snow_depth, env_wetness, env_storm, env_wind, env_moon_phase, env_phenomena, env_celestial, env_frost)
	var occ := env_festival_id if not env_festival_id.is_empty() else env_event_id
	var wmode := "light_snow" if env_snow > 0.1 else ("rain" if env_rain > 0.1 else "clear")
	var phase := "late_night" if env_daylight.x >= 0.56 else ("evening" if env_daylight.y >= 0.24 else "day")
	var v_env := {"weather_mode": wmode, "phase": phase, "minute": env_minute, "occasion": occ}
	set_npc_env_context(env_daylight, v_env, env_season)


func set_npc_env_context(new_daylight: Vector3, env: Dictionary, new_season := -1) -> void:
	_last_npc_env = env.duplicate()
	var s_use := new_season if new_season >= 0 else env_season
	if neighbors_panel != null:
		neighbors_panel.set_environment(new_daylight, env, s_use)
	if courtyard_neighbors != null:
		courtyard_neighbors.set_environment(new_daylight, env)
	if storehouse_neighbors != null:
		storehouse_neighbors.set_environment(new_daylight, env)
	if teahouse_neighbors != null:
		teahouse_neighbors.set_environment(new_daylight, env)
	if shop_panel != null and shop_panel.has_method("set_npc_environment"):
		shop_panel.set_npc_environment(new_daylight, env, s_use)


func maybe_play_welcome_ceremony() -> bool:
	if welcome_ceremony == null or not active_drawer.is_empty():
		return false
	var ptier := int(_full_snapshot.get("camp_npcs", {}).get("pending_welcome_tier", 0))
	if ptier <= 1 or _acked_welcome_tiers.has(ptier):
		return false
	if welcome_ceremony.is_active and welcome_ceremony.active_tier == ptier:
		welcome_ceremony.visible = true
		return true
	welcome_ceremony.start_ceremony(ptier, _full_snapshot, _last_npc_env)
	move_child(welcome_ceremony, get_child_count() - 1)
	if is_instance_valid(transition_veil):
		move_child(transition_veil, get_child_count() - 1)
	if courtyard_neighbors != null and courtyard_neighbors.visible:
		var active_ids := courtyard_neighbors.active_npc_ids()
		if not active_ids.is_empty():
			courtyard_neighbors.show_bubble(active_ids[0], GameText.camp_ui("camp_management.maybe_play_welcome_ceremony"), true)
	sound_requested.emit("chime")
	return true


func is_drawer_open() -> bool:
	return not active_drawer.is_empty()


func is_full_interior_open() -> bool:
	return active_drawer in ["store", "visitors", "neighbors", "shop"]


func _effective_room() -> String:
	return _pending_room if transition_active else active_drawer


func handle_escape() -> bool:
	# If mid-transition into a room, cancel gracefully back to Courtyard instead of closing the window!
	if transition_active:
		if _transition_tween != null:
			_transition_tween.kill()
			_transition_tween = null
		transition_active = false
		_pending_room = ""
		if transition_veil != null:
			transition_veil.visible = false
		stage.scale = Vector2.ONE
		stage.pivot_offset = Vector2.ZERO
		_apply_room_state("", active_drawer, false)
		sound_requested.emit("paper")
		return true
	# Nested Esc: close Welcome Ceremony / open NPC QuickMenu / sub-popover / candidate drawer first; next Esc returns to Courtyard!
	if active_drawer.is_empty() and welcome_ceremony != null and welcome_ceremony.visible and welcome_ceremony.handle_escape():
		return true
	if active_drawer.is_empty() and courtyard_neighbors != null and courtyard_neighbors.handle_escape():
		sound_requested.emit("paper")
		return true
	if active_drawer.is_empty() and courtyard_heroes != null and courtyard_heroes.handle_escape():
		sound_requested.emit("paper")
		return true
	if active_drawer == "store" and storehouse_neighbors != null and storehouse_neighbors.handle_escape():
		sound_requested.emit("paper")
		return true
	if active_drawer == "visitors" and teahouse_neighbors != null and teahouse_neighbors.handle_escape():
		sound_requested.emit("paper")
		return true
	if active_drawer == "store" and ledger_open:
		set_ledger_open(false)
		sound_requested.emit("paper")
		return true
	if active_drawer == "visitors" and recruit_drawer_open:
		set_recruit_drawer_open(false, true)
		sound_requested.emit("paper")
		return true
	if active_drawer == "neighbors" and neighbors_panel != null and neighbors_panel.handle_escape():
		sound_requested.emit("paper")
		return true
	if active_drawer == "shop" and shop_panel != null and shop_panel.has_method("handle_escape") and shop_panel.handle_escape():
		sound_requested.emit("paper")
		return true
	if not active_drawer.is_empty():
		open_drawer("")
		sound_requested.emit("paper")
		return true
	return false


func toggle_drawer(tab: String) -> void:
	open_drawer("" if _effective_room() == tab else tab)


func set_ledger_open(open: bool) -> void:
	ledger_open = open and active_drawer == "store"
	if ledger_dismiss != null:
		ledger_dismiss.visible = ledger_open
	if ledger_popover != null:
		ledger_popover.visible = ledger_open
		if ledger_open:
			_refresh_ledger_popover()
			_layout_storehouse_overlays.call_deferred()
	if ledger_btn != null:
		_style_wood_plaque_button(ledger_btn, ledger_open)


func show_notice(text: String) -> void:
	if result_label == null or text.is_empty():
		return
	result_label.text = text
	result_label.show()
	if result_toast != null:
		result_toast.show()
	if result_timer != null:
		result_timer.start()
	_layout_stage_objects.call_deferred()


func _maybe_trigger_storehouse_spoils() -> void:
	if active_drawer != "store" or storehouse_stage == null:
		return
	var hub: Dictionary = _full_snapshot.get("camp_hub", {})
	var seq := int(hub.get("last_spoils_seq", 0))
	if seq > _seen_spoils_seq:
		_seen_spoils_seq = seq
		var spoils: Dictionary = hub.get("last_spoils", {})
		if not spoils.is_empty():
			storehouse_stage.trigger_expedition_spoils(spoils)
			sound_requested.emit("chime")


func set_recruit_drawer_open(open: bool, animate := true) -> void:
	var next_open := open and active_drawer == "visitors" and not selected_candidate_id.is_empty()
	recruit_drawer_open = next_open
	if not next_open:
		selected_candidate_id = ""
		if teahouse_stage != null:
			teahouse_stage.set_selected_candidate("", false)
	if _recruit_drawer_tween != null:
		_recruit_drawer_tween.kill()
		_recruit_drawer_tween = null
	var target_t := 1.0 if next_open else 0.0
	if animate and motion_enabled and is_visible_in_tree():
		if next_open and recruit_drawer_slot != null:
			recruit_drawer_slot.visible = true
		_recruit_drawer_tween = TweenSlots.restart_tween(self, &"recruit_drawer_tween").set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_recruit_drawer_tween.tween_method(_apply_recruit_drawer_progress, _recruit_drawer_t, target_t, 0.17)
		if not next_open:
			_recruit_drawer_tween.finished.connect(func():
				if not recruit_drawer_open and recruit_drawer_slot != null:
					recruit_drawer_slot.visible = false)
	else:
		_apply_recruit_drawer_progress(target_t)
		if recruit_drawer_slot != null:
			recruit_drawer_slot.visible = next_open


func _apply_recruit_drawer_progress(t: float) -> void:
	_recruit_drawer_t = clampf(t, 0.0, 1.0)
	_layout_recruit_drawer()
	if teahouse_stage != null:
		teahouse_stage.set_drawer_transition(_recruit_drawer_t, RECRUIT_DRAWER_W + 18.0, recruit_drawer_open)


func _layout_recruit_drawer() -> void:
	if recruit_drawer_slot == null or recruit_dossier == null or size.x <= 40.0:
		return
	var slide_offset := (1.0 - _recruit_drawer_t) * (RECRUIT_DRAWER_W + 24.0)
	var drawer_h := recruit_dossier.get_combined_minimum_size().y
	var top_y := floorf(52.0 + maxf(0.0, size.y - 64.0 - drawer_h) * 0.5)
	recruit_drawer_slot.position = Vector2(size.x - RECRUIT_DRAWER_W - 14.0 + slide_offset, top_y)
	recruit_drawer_slot.size = Vector2(RECRUIT_DRAWER_W, drawer_h)
	recruit_dossier.size = recruit_drawer_slot.size
	recruit_drawer_slot.modulate.a = clampf(0.15 + _recruit_drawer_t * 0.85, 0.0, 1.0)


func select_candidate(hero_id: String, animate := true) -> void:
	if hero_id.is_empty():
		set_recruit_drawer_open(false, animate)
		return
	var members: Dictionary = _full_snapshot.get("members", {})
	var data: Dictionary = members.get(hero_id, {})
	if data.is_empty() or bool(data.get("owned", false)):
		set_recruit_drawer_open(false, animate)
		return
	selected_candidate_id = hero_id
	if recruit_dossier != null and not _full_snapshot.is_empty():
		recruit_dossier.present_candidate(_full_snapshot, selected_candidate_id)
	if teahouse_stage != null:
		teahouse_stage.set_selected_candidate(selected_candidate_id, animate)
	set_recruit_drawer_open(true, animate)
	for child in visitors.get_children():
		if child.has_meta("candidate_id"):
			child.set_meta("selected", String(child.get_meta("candidate_id")) == selected_candidate_id)


func _on_teahouse_candidate_clicked(hero_id: String) -> void:
	if recruit_drawer_open and selected_candidate_id == hero_id:
		sound_requested.emit("paper")
		set_recruit_drawer_open(false, true)
		return
	sound_requested.emit("wood")
	select_candidate(hero_id, true)


func _on_teahouse_empty_clicked() -> void:
	if recruit_drawer_open:
		sound_requested.emit("paper")
		set_recruit_drawer_open(false, true)


func _on_teahouse_recruit_requested(hero_id: String) -> void:
	var h_name := String(_full_snapshot.get("members", {}).get(hero_id, {}).get("hero", {}).get("name", ""))
	sound_requested.emit("recruit_seal")
	if teahouse_stage != null:
		teahouse_stage.play_recruit_celebration(hero_id, h_name)
	recruit_requested.emit(hero_id)


func open_drawer(tab: String, instant := false) -> void:
	if not is_node_ready():
		active_drawer = tab
		return
	var prev := active_drawer
	var next := tab if CampContract.is_valid_room(tab) else ""
	if transition_active and next == _pending_room:
		return
	if prev == next and not transition_active:
		_sync_window_chrome()
		return

	var cancelled_mid_transition := false
	if _transition_tween != null:
		_transition_tween.kill()
		_transition_tween = null
		transition_active = false
		_pending_room = ""
		cancelled_mid_transition = true
		if transition_veil != null:
			transition_veil.visible = false
		stage.scale = Vector2.ONE
		stage.pivot_offset = Vector2.ZERO
	if cancelled_mid_transition and prev == next:
		# Player clicked back to the room they were leaving before midpoint: settle cleanly without a bogus slide!
		last_transition_kind = "instant"
		_apply_room_state(next, prev, false)
		return

	# Determine spatial transition choreography
	var kind := "instant"
	if prev.is_empty() and next in ["store", "visitors", "neighbors", "shop"]:
		kind = "courtyard_to_interior"
	elif prev in ["store", "visitors", "neighbors", "shop"] and next.is_empty():
		kind = "interior_to_courtyard"
	elif prev != "" and next != "":
		kind = "room_slide_right" if int(ROOM_ORDER.get(next, 1)) > int(ROOM_ORDER.get(prev, 1)) else "room_slide_left"
	elif prev == "expansion" or next == "expansion":
		kind = "main_hall_drawer"
	last_transition_kind = kind

	# Close transient sub-drawers on room switch
	set_ledger_open(false)
	if next != "visitors":
		selected_candidate_id = ""
		recruit_drawer_open = false
		_recruit_drawer_t = 0.0
		if recruit_drawer_slot != null:
			recruit_drawer_slot.visible = false
		if teahouse_stage != null:
			teahouse_stage.set_selected_candidate("", false)
			teahouse_stage.set_drawer_transition(0.0, 0.0, false)

	var can_animate := not instant and motion_enabled and is_visible_in_tree() and size.x > 80.0 and size.y > 80.0
	if not can_animate or kind == "main_hall_drawer" or kind == "instant":
		_apply_room_state(next, prev, can_animate)
		return

	# Animated shoji-screen spatial transition!
	transition_active = true
	_pending_room = next
	_shoji_mode = kind
	_shoji_direction = 1 if (kind == "room_slide_right" or (kind == "courtyard_to_interior" and next == "visitors")) else -1
	transition_veil.visible = true
	_shoji_progress = 0.0
	transition_veil.queue_redraw()

	_transition_tween = TweenSlots.restart_tween(self, &"transition_tween")
	if kind == "courtyard_to_interior":
		# 1. Brief doorway zoom toward clicked building (~0.10s) + shoji screen closing
		var target_r: Rect2 = art.depot_rect() if next == "store" else (art.neighbors_rect() if next == "neighbors" else (art.shop_stall_rect() if next == "shop" else art.recruit_rect()))
		stage.pivot_offset = target_r.get_center()
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_transition_tween.tween_property(stage, "scale", Vector2(1.09, 1.09), 0.10)
		_transition_tween.parallel().tween_method(_set_shoji_progress, 0.0, 0.5, 0.10)
		_transition_tween.tween_callback(func():
			stage.scale = Vector2.ONE
			stage.pivot_offset = Vector2.ZERO
			_apply_room_state(next, prev, false))
		# 2. Warm shoji screen sliding open revealing the full-bleed interior (~0.15s)
		_transition_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_transition_tween.tween_method(_set_shoji_progress, 0.5, 1.0, 0.15)
		_transition_tween.tween_callback(_finish_room_transition)
	elif kind == "interior_to_courtyard":
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_transition_tween.tween_method(_set_shoji_progress, 0.0, 0.5, 0.08)
		_transition_tween.tween_callback(func():
			_apply_room_state("", prev, false)
			stage.pivot_offset = size * 0.5
			stage.scale = Vector2(1.04, 1.04))
		_transition_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_transition_tween.tween_method(_set_shoji_progress, 0.5, 1.0, 0.14)
		_transition_tween.parallel().tween_property(stage, "scale", Vector2.ONE, 0.14)
		_transition_tween.tween_callback(_finish_room_transition)
	else:
		# Crisp directional horizontal shoji slide between rooms
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_transition_tween.tween_method(_set_shoji_progress, 0.0, 0.5, 0.08)
		_transition_tween.tween_callback(func(): _apply_room_state(next, prev, false))
		_transition_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_transition_tween.tween_method(_set_shoji_progress, 0.5, 1.0, 0.13)
		_transition_tween.tween_callback(_finish_room_transition)


func _set_shoji_progress(val: float) -> void:
	_shoji_progress = clampf(val, 0.0, 1.0)
	if is_instance_valid(transition_veil):
		transition_veil.queue_redraw()


func _finish_room_transition() -> void:
	transition_active = false
	_transition_tween = null
	_pending_room = ""
	stage.scale = Vector2.ONE
	stage.pivot_offset = Vector2.ZERO
	if is_instance_valid(transition_veil):
		transition_veil.visible = false


func _draw_transition_veil() -> void:
	CampManagementCanvas.draw_transition_veil(self)


func _apply_room_state(next: String, prev: String, animate_main_hall: bool) -> void:
	active_drawer = next
	var in_room := not active_drawer.is_empty()
	var in_main := active_drawer == "expansion"
	var in_store := active_drawer == "store"
	var in_tea := active_drawer == "visitors"
	var in_neighbors := active_drawer == "neighbors"
	var in_shop := active_drawer == "shop"
	var full_interior := in_store or in_tea or in_neighbors or in_shop
	if welcome_ceremony != null and welcome_ceremony.is_active:
		welcome_ceremony.visible = not in_room

	# Reset stale hover/cursor states across all rooms on switch
	if art != null:
		art.hovered_zone = ""
		art.set_hovered_prop("")
	if courtyard_heroes != null and in_room:
		courtyard_heroes.dismiss_bubble()
	if not in_store:
		set_ledger_open(false)
		_focused_smelt_mat = ""
	_veranda_yield_hovered = false
	for hkey in _hotspot_buttons:
		var hbtn: Button = _hotspot_buttons[hkey]
		var htag: Label = hbtn.get_node_or_null("Plaque")
		if htag != null:
			htag.add_theme_color_override("font_color", Color("f7ecd4"))
			htag.modulate.a = 0.94
	if stage != null:
		stage.mouse_default_cursor_shape = Control.CURSOR_ARROW
		stage.tooltip_text = ""
	if storehouse_stage != null:
		storehouse_stage.clear_hover_state()
	if teahouse_stage != null:
		teahouse_stage.clear_hover_state()

	# Hide VerandaDock & Overview HUD inside ALL 3 sub-views; Courtyard only!
	veranda_dock.visible = not in_room
	overview.visible = not in_room
	hotspots.visible = not in_room
	room_top_bar.visible = in_room
	back_to_courtyard_btn.visible = in_room
	ledger_btn.visible = in_store
	roster_cap_plaque.visible = in_tea
	swap.visible = in_tea and _visitor_count > 0
	if invite_tea_btn != null:
		invite_tea_btn.visible = in_tea and _visitor_count > 0 and _recruit_invite_qty > 0
	preview_bar.visible = in_main

	# Show exact stage/view for each room — set solo_hall_mode BEFORE resizing Art so horizon_y stays locked to floor_y()!
	stage.visible = not full_interior
	art.visible = not full_interior
	art.solo_hall_mode = in_main
	art.offset_bottom = 0.0 if in_main else -62.0
	if not in_main and art != null:
		art.blueprint_active = false
		art.set_preview_level(0)
	if not in_main:
		if result_label != null:
			result_label.hide()
		if result_toast != null:
			result_toast.hide()
		if result_timer != null:
			result_timer.stop()
	drawer.visible = in_main
	storehouse_view.visible = in_store
	teahouse_view.visible = in_tea
	if neighbors_panel != null:
		neighbors_panel.visible = in_neighbors
		if not in_neighbors:
			neighbors_panel.set_dossier_open(false, false)
			_pending_neighbor_id = ""
		else:
			if not _full_snapshot.is_empty():
				neighbors_panel.present(_full_snapshot)
			if not _pending_neighbor_id.is_empty():
				var nid := _pending_neighbor_id
				_pending_neighbor_id = ""
				neighbors_panel.select_npc(nid, false)
	if shop_panel != null:
		shop_panel.visible = in_shop
		if not in_shop:
			_pending_shop_station = ""
			if shop_panel.has_method("close_drawer"):
				shop_panel.close_drawer()
			if shop_panel.has_method("_close_osuzu_card"):
				shop_panel._close_osuzu_card()
		else:
			if not _full_snapshot.is_empty() and shop_panel.has_method("present"):
				shop_panel.present(_full_snapshot)
			if not _pending_shop_station.is_empty():
				var st_key := _pending_shop_station
				_pending_shop_station = ""
				if shop_panel.has_method("open_station"):
					shop_panel.open_station(st_key)

	# Panoramic Tea House on entry: zero candidate selected until player clicks a hero!
	if in_tea and prev != "visitors":
		selected_candidate_id = ""
		recruit_drawer_open = false
		_recruit_drawer_t = 0.0
		if recruit_drawer_slot != null:
			recruit_drawer_slot.visible = false
		if teahouse_stage != null:
			teahouse_stage.present_candidates(_full_snapshot, "")
			teahouse_stage.set_drawer_transition(0.0, 0.0, false)

	_sync_window_chrome()
	_sync_room_switcher()
	_sync_dock_buttons()
	_sync_preview_pills()
	_arrange()
	if in_main:
		_arrange.call_deferred()

	var target_shift := -MAIN_HALL_DRAWER_W * 0.50 if in_main else 0.0
	if _shift_tween != null:
		_shift_tween.kill()
		_shift_tween = null
	if animate_main_hall and motion_enabled and is_visible_in_tree():
		_shift_tween = TweenSlots.restart_tween(self, &"shift_tween").set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_shift_tween.tween_property(art, "center_shift_x", target_shift, 0.17)
		_shift_tween.parallel().tween_method(func(_v): _layout_stage_objects(), 0.0, 1.0, 0.17)
		if in_main:
			var final_left := -MAIN_HALL_DRAWER_W - 14.0
			drawer.offset_left = final_left + 36.0
			drawer.offset_right = -14.0 + 36.0
			drawer.modulate.a = 0.0
			_shift_tween.parallel().tween_property(drawer, "offset_left", final_left, 0.16)
			_shift_tween.parallel().tween_property(drawer, "offset_right", -14.0, 0.16)
			_shift_tween.parallel().tween_property(drawer, "modulate:a", 1.0, 0.14)
	else:
		drawer.modulate.a = 1.0
		art.center_shift_x = target_shift
		_layout_stage_objects()

	if in_store:
		_layout_storehouse_overlays.call_deferred()
		_maybe_trigger_storehouse_spoils()
		if not _pending_store_focus.is_empty():
			var focus_target := _pending_store_focus
			_pending_store_focus = ""
			if storehouse_stage != null:
				storehouse_stage.set_focused_resource(focus_target)
				storehouse_stage.jostle_bay(focus_target)
			if focus_target == "gold" and gold_plaque != null:
				gold_plaque.grab_focus()
			elif materials != null:
				var mnode: Control = materials.get_node_or_null(focus_target)
				if mnode != null:
					mnode.grab_focus()
	elif not _pending_store_focus.is_empty():
		_pending_store_focus = ""


func _sync_window_chrome() -> void:
	if not visible:
		return
	var in_room := not active_drawer.is_empty()
	var full_interior := active_drawer in ["store", "visitors", "neighbors", "shop"]
	if backdrop != null:
		backdrop.visible = not full_interior
		backdrop.set_motion_enabled(motion_enabled and not full_interior)
	if window_close_btn != null:
		window_close_btn.visible = not in_room


func _sync_room_switcher() -> void:
	for key in room_switch_buttons:
		var k := String(key)
		var btn: Button = room_switch_buttons[key]
		var active: bool = active_drawer == k
		btn.set_pressed_no_signal(active)
		btn.tooltip_text = GameText.tooltips("camp_management.sync_room_switcher.btn") if active else String(ROOM_TIPS.get(k, ""))
		_style_wood_plaque_button(btn, active)
	if _switcher_expand_dot != null:
		_switcher_expand_dot.visible = _can_expand and active_drawer != "expansion"
	if _switcher_mithril_dot != null:
		_switcher_mithril_dot.visible = _mithril_full and active_drawer != "store"
	if _switcher_neighbors_dot != null:
		_switcher_neighbors_dot.visible = _neighbors_attention and active_drawer != "neighbors"
	if _switcher_shop_dot != null:
		_switcher_shop_dot.visible = _caravan_active and _caravan_offers_left > 0 and active_drawer != "shop"


func _sync_dock_buttons() -> void:
	var pairs := [
		[expand_tab, "expansion", GameText.camp_ui("camp_management.sync_dock_buttons")],
		[visitors_tab, "visitors", GameText.camp_ui("camp_management.sync_dock_buttons_2")],
		[store_tab, "store", GameText.camp_ui("camp_management.sync_dock_buttons_3")],
	]
	if neighbors_tab != null:
		pairs.append([neighbors_tab, "neighbors", GameText.camp_ui("camp_management.ready.neighbors_tab_text")])
	for entry in pairs:
		var btn: Button = entry[0]
		var key: String = entry[1]
		var active: bool = active_drawer == key
		btn.text = entry[2]
		btn.set_pressed_no_signal(active)
		if active:
			UI.style_estate_seal_button(btn, 14.0, 5.0, false)
		else:
			UI.style_estate_button(btn, 14.0, 5.0)
	if _courtyard_expand_dot != null:
		_courtyard_expand_dot.visible = _can_expand
	if _switcher_expand_dot != null:
		_switcher_expand_dot.visible = _can_expand and active_drawer != "expansion"
	if _courtyard_mithril_dot != null:
		_courtyard_mithril_dot.visible = _mithril_full
	if _switcher_mithril_dot != null:
		_switcher_mithril_dot.visible = _mithril_full and active_drawer != "store"
	if _courtyard_neighbors_dot != null:
		_courtyard_neighbors_dot.visible = _neighbors_attention
	if _switcher_neighbors_dot != null:
		_switcher_neighbors_dot.visible = _neighbors_attention and active_drawer != "neighbors"
	if _courtyard_shop_dot != null:
		_courtyard_shop_dot.visible = _caravan_active and _caravan_offers_left > 0
	if _switcher_shop_dot != null:
		_switcher_shop_dot.visible = _caravan_active and _caravan_offers_left > 0 and active_drawer != "shop"


func _apply_courtyard_text_theme() -> void:
	for label in [overview.get_node("Identity/CampTitle"), overview.get_node("Identity/CampLevel")]:
		label.add_theme_color_override("font_color", SKY_IVORY)
		label.add_theme_color_override("font_shadow_color", SKY_SHADOW)
		label.add_theme_constant_override("shadow_offset_y", 1)
		label.add_theme_constant_override("shadow_outline_size", 2)
	overview.get_node("Identity/CampTitle").text = Glossary.page_full("camp")
	for key in ["Gold", "Wood"]:
		var row := overview.get_node("Income/" + key)
		var icon: TextureRect = row.get_node("Icon")
		icon.texture = UI.resource_icon(key.to_lower())
		UI.set_icon_surface(icon, &"dark_color")
		row.get_node("Unit").add_theme_color_override("font_color", WOOD_WARM)
		var amount: Label = row.get_node("Amount")
		amount.add_theme_color_override("font_color", Color("fae7b4"))
		amount.add_theme_color_override("font_shadow_color", SKY_SHADOW)
		amount.add_theme_constant_override("shadow_offset_y", 1)
	for label in [overview.get_node("CampIncome"), overview.get_node("CampTimer")]:
		label.add_theme_color_override("font_color", WOOD_WARM)
		label.add_theme_color_override("font_shadow_color", SKY_SHADOW)
		label.add_theme_constant_override("shadow_offset_y", 1)


func _on_art_resized() -> void:
	_sync_backdrop_horizon()
	_layout_stage_objects()


func _sync_backdrop_horizon() -> void:
	if backdrop == null or art == null or not is_inside_tree() or not backdrop.is_inside_tree():
		return
	var art_rect := art.get_global_rect()
	var back_rect := backdrop.get_global_rect()
	if art_rect.size.y > 40.0 and back_rect.size.y > 40.0:
		var fy: float = art_rect.position.y + float(art.floor_y()) - back_rect.position.y
		backdrop.set_horizon(fy)


func _layout_stage_objects() -> void:
	if art == null or not is_node_ready():
		return
	var hr: Rect2 = art.house_rect()
	if _hotspot_buttons.has("expansion"):
		var hall_btn: Button = _hotspot_buttons.expansion
		hall_btn.position = hr.position + Vector2(hr.size.x * 0.14, hr.size.y * 0.14)
		hall_btn.size = Vector2(hr.size.x * 0.72, hr.size.y * 0.78).max(Vector2(80.0, 80.0))
		var plaque: Label = hall_btn.get_node("Plaque")
		plaque.position = Vector2((hall_btn.size.x - 84.0) * 0.5, hall_btn.size.y - 20.0)
		plaque.size = Vector2(84.0, 22.0)
	if _hotspot_buttons.has("store"):
		var dr: Rect2 = art.depot_rect()
		var depot_btn: Button = _hotspot_buttons.store
		depot_btn.visible = art.storehouse_sprite != null and art.storehouse_sprite.visible
		depot_btn.position = dr.position - Vector2(6.0, 6.0)
		depot_btn.size = dr.size + Vector2(12.0, 22.0)
		var plaque: Label = depot_btn.get_node("Plaque")
		plaque.position = Vector2((depot_btn.size.x - 76.0) * 0.5, depot_btn.size.y - 30.0)
		plaque.size = Vector2(76.0, 22.0)

	# Courtyard waiting candidates cleanly placed in front of the Tea House veranda without clashing with lanterns
	var rr: Rect2 = art.recruit_rect()
	var v_anchor: Vector2 = art.visitors_anchor()
	var actors := courtyard_visitors.get_children()
	var show_courtyard_visitors: bool = not actors.is_empty() and active_drawer.is_empty() and art.recruit_sprite != null and bool(art.recruit_sprite.visible)
	courtyard_visitors.visible = show_courtyard_visitors
	if courtyard_neighbors != null:
		courtyard_neighbors.visible = active_drawer.is_empty() and art.storehouse_sprite != null and bool(art.storehouse_sprite.visible)
	if courtyard_heroes != null:
		courtyard_heroes.visible = active_drawer.is_empty() and art.storehouse_sprite != null and bool(art.storehouse_sprite.visible)
		courtyard_heroes.set_floor_y(float(art.floor_y()))
	if active_drawer.is_empty() and is_visible_in_tree():
		maybe_play_welcome_ceremony()
	var actor_w := 58.0
	var actor_h := 68.0
	var actor_step := 44.0
	for i in actors.size():
		var holder: Control = actors[i]
		holder.position = Vector2(v_anchor.x + float(i) * actor_step, v_anchor.y - actor_h + 6.0)
		holder.size = Vector2(actor_w, actor_h)
	if _hotspot_buttons.has("visitors"):
		var v_btn: Button = _hotspot_buttons.visitors
		v_btn.visible = art.recruit_sprite != null and art.recruit_sprite.visible
		v_btn.position = rr.position - Vector2(6.0, 6.0)
		v_btn.size = rr.size + Vector2(12.0, 22.0)
		var plaque: Label = v_btn.get_node("Plaque")
		plaque.text = GameText.camp_ui("camp_management.layout_stage_objects.plaque_text")
		plaque.position = Vector2((v_btn.size.x - 68.0) * 0.5, v_btn.size.y - 30.0)
		plaque.size = Vector2(68.0, 22.0)
	if _hotspot_buttons.has("neighbors"):
		var nr: Rect2 = art.neighbors_rect()
		var n_btn: Button = _hotspot_buttons.neighbors
		n_btn.visible = nr.size.x > 40.0 and art.storehouse_sprite != null and art.storehouse_sprite.visible
		n_btn.position = nr.position
		n_btn.size = nr.size
		var plaque: Label = n_btn.get_node("Plaque")
		plaque.text = GameText.camp_ui("camp_management.layout_stage_objects.plaque_text_2")
		plaque.position = Vector2((n_btn.size.x - 58.0) * 0.5, n_btn.size.y - 22.0)
		plaque.size = Vector2(58.0, 22.0)
	if _hotspot_buttons.has("shop"):
		var sr: Rect2 = art.shop_stall_rect()
		var s_btn: Button = _hotspot_buttons.shop
		s_btn.visible = sr.size.x > 40.0 and art.storehouse_sprite != null and art.storehouse_sprite.visible
		s_btn.position = sr.position
		s_btn.size = sr.size
		var plaque: Label = s_btn.get_node("Plaque")
		plaque.text = GameText.camp_ui("camp_management.layout_stage_objects.plaque_text_3")
		plaque.position = Vector2((s_btn.size.x - 58.0) * 0.5, s_btn.size.y - 22.0)
		plaque.size = Vector2(58.0, 22.0)
	if preview_bar != null and preview_bar.visible:
		var left_center := hr.position.x + hr.size.x * 0.5
		var pb_sz := preview_bar.get_combined_minimum_size()
		preview_bar.size = pb_sz
		preview_bar.position = Vector2(floorf(maxf(14.0, left_center - pb_sz.x * 0.5)), floorf(minf(size.y - 52.0, art.floor_y() + 26.0)))
	if result_toast != null and result_toast.visible:
		var toast_sz := result_toast.get_combined_minimum_size()
		var max_w := maxf(160.0, art.size.x - (MAIN_HALL_DRAWER_W + 48.0 if active_drawer == "expansion" else 48.0))
		var tw := minf(max_w, maxf(toast_sz.x, 120.0))
		var cx := float(art.center_x())
		var tx := clampf(cx - tw * 0.5, 16.0, maxf(16.0, art.size.x - tw - (MAIN_HALL_DRAWER_W + 28.0 if active_drawer == "expansion" else 16.0)))
		result_toast.size = Vector2(floorf(tw), floorf(maxf(30.0, toast_sz.y)))
		result_toast.position = Vector2(floorf(tx), 56.0)


func _layout_storehouse_overlays() -> void:
	if storehouse_stage == null:
		return
	if materials != null:
		materials.queue_sort()
	if gold_plaque != null:
		var gr: Rect2 = storehouse_stage.plaque_rect("gold")
		gold_plaque.position = gr.position
		gold_plaque.size = gr.size
	if ledger_popover != null and ledger_popover.visible:
		ledger_popover.position = Vector2(104.0, 48.0)
		var min_sz := ledger_popover.get_combined_minimum_size()
		ledger_popover.size = Vector2(maxf(328.0, min_sz.x), min_sz.y)


func present_courtyard_visitors(rows: Array) -> void:
	CampManagementPresenter.present_courtyard_visitors(self, rows)


static func _format_hall_rate(current: int, next: int) -> String:
	var amount := CopyFormat.amount_exact(current)
	return CopyFormat.arrow_step(amount, CopyFormat.amount_exact(next)) if current != next else amount


func present(snapshot: Dictionary) -> void:
	_full_snapshot = snapshot
	_recruit_invite_qty = 0
	var bag_d: Dictionary = snapshot.get("bag", {})
	for s_raw in bag_d.get("slots", []):
		if s_raw is Dictionary and String(s_raw.get("kind", "")) == "item" and String(s_raw.get("id", "")) == "recruit_invite":
			_recruit_invite_qty = int(s_raw.get("qty", 0))
			break
	if invite_tea_btn != null:
		invite_tea_btn.text = GameText.camp_ui("camp_management.present.invite_tea_btn_text") % _recruit_invite_qty
		invite_tea_btn.visible = active_drawer == "visitors" and _visitor_count > 0 and _recruit_invite_qty > 0
	var camp: Dictionary = snapshot.camp
	var level := int(camp.level)
	var capped := bool(snapshot.get("camp_at_cap", false))
	var completed := bool(snapshot.get("camp_at_maximum", false))
	_can_expand = not capped and bool(camp.get("action", {}).get("ok", false))
	_mithril_full = int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 3)))
	art.set_level(level)
	overview.get_node("Identity/CampLevel").text = CopyFormat.level(level)
	next_badge.set_level(level, "→ %d" % (level + 1))

	var gold_hr := roundi(float(camp.gold_per_tick) * 3600.0 / float(camp.period))
	var wood_hr := roundi(float(camp.wood_per_tick) * 3600.0 / float(camp.period))
	var next_gold_hr := roundi(float(camp.get("next_gold_per_tick", camp.gold_per_tick)) * 3600.0 / float(camp.period))
	var next_wood_hr := roundi(float(camp.get("next_wood_per_tick", camp.wood_per_tick)) * 3600.0 / float(camp.period))

	# Zero-duplication Main Hall roller header: Lv appears ONCE, yield increase shown inline!
	drawer_title.text = "Lv.%d" % level if capped else "Lv.%d → %d" % [level, level + 1]
	if main_hall_gold_rate != null:
		main_hall_gold_rate.text = _format_hall_rate(gold_hr, next_gold_hr if not capped else gold_hr)
		main_hall_wood_rate.text = _format_hall_rate(wood_hr, next_wood_hr if not capped else wood_hr)

	overview.get_node("Income/Gold/Amount").text = str(gold_hr)
	overview.get_node("Income/Wood/Amount").text = str(wood_hr)
	var timing: String = CopyCatalog.camp_tooltip("auto_income_fmt") % [camp.period, camp.gold_per_tick, camp.wood_per_tick]
	ResourceTooltip.assign(overview.get_node("CampIncome"), timing)
	ResourceTooltip.assign(overview.get_node("CampTimer"), timing)
	if veranda_water_clock != null:
		veranda_water_clock.tooltip_text = timing

	expansion.get_node("NextLevel").text = GameText.camp_ui("camp_management.present.text") if completed else GameText.camp_ui("camp_management.present.text_2") if capped else "Lv.%d → %d" % [level, level + 1]
	expansion.get_node("NextLevel").visible = capped
	expansion.get_node("LevelTransition").visible = false
	expansion.get_node("CostHeading").visible = not capped
	_present_costs(snapshot, capped)
	var frontier: Dictionary = snapshot.get("camp_frontier", {})
	var region_name := str(frontier.get("name", ""))
	var region_progress := int(frontier.get("progress", snapshot.get("progress", 0)))
	var progress_text := GameText.camp_ui("camp_management.present.progress_text") % [region_progress, snapshot.get("progress_full", 0), snapshot.get("followers", 0), snapshot.get("duel_followers", 0)]
	var gate_hint: String = CopyCatalog.CAMP["duel_unlock_cap_hint"] if bool(frontier.get("can_raise_cap", true)) else GameText.camp_ui("camp_management.present.gate_hint") % int(snapshot.get("camp_cap", level))
	var frontier_hint: String = (region_name + " · " if not region_name.is_empty() else "") + progress_text + "\n" + gate_hint
	var benefit: Label = expansion.get_node("Benefit")
	benefit.text = GameText.camp_ui("camp_management.present.benefit_text") % snapshot.level_cap if completed else GameText.camp_ui("camp_management.present.benefit_text_2") if capped else " · ".join(_upgrade_benefits(snapshot))
	if capped and not completed and not region_name.is_empty():
		benefit.text = GameText.camp_ui("camp_management.present.benefit_text_3") % [region_name, region_progress, snapshot.get("progress_full", 0)]
	# Hide Benefit when normal because scale deltas now render IN-PLACE inside the 4 tiles (zero duplication!)
	benefit.visible = capped
	var production_hint := (GameText.tooltips("camp_management.present.benefit", true) % [camp.gold_per_tick, camp.wood_per_tick] if completed else GameText.tooltips("camp_management.present.benefit_2", true) % [camp.get("next_gold_per_tick", camp.gold_per_tick), camp.get("next_wood_per_tick", camp.wood_per_tick)])
	ResourceTooltip.assign(benefit, GameText.tooltips("detail.two_lines", true) % [production_hint, frontier_hint])

	var upgrade_btn: Button = expansion.get_node("CampUpgrade")
	var expedition_btn: Button = expansion.get_node("Expedition")
	upgrade_btn.text = GameText.camp_ui("camp_management.present.upgrade_btn_text") if capped else GameText.camp_ui("camp_management.present.upgrade_btn_text_2")
	upgrade_btn.visible = not capped
	expedition_btn.visible = capped
	expedition_btn.text = GameText.camp_ui("camp_management.present.expedition_btn_text") if completed else GameText.camp_ui("camp_management.present.expedition_btn_text_2")

	_present_capacity(snapshot, capped)
	_present_visitors_status(snapshot)
	_present_result(snapshot)

	if storehouse_stage != null:
		storehouse_stage.present(snapshot)
	if teahouse_stage != null:
		teahouse_stage.set_environment(env_daylight, env_season, level)
		teahouse_stage.present_candidates(snapshot, selected_candidate_id)
		_visitor_count = teahouse_stage.candidate_count()
		if swap != null:
			swap.visible = active_drawer == "visitors" and _visitor_count > 0
		# If currently selected candidate was just recruited, close the 招贤帖 drawer gracefully!
		if recruit_drawer_open and not selected_candidate_id.is_empty():
			var sel_data: Dictionary = snapshot.get("members", {}).get(selected_candidate_id, {})
			if sel_data.is_empty() or bool(sel_data.get("owned", false)):
				set_recruit_drawer_open(false, true)
			elif recruit_dossier != null:
				recruit_dossier.present_candidate(snapshot, selected_candidate_id)

	if ledger_open:
		_refresh_ledger_popover()
	_present_hub(snapshot)
	_neighbors_attention = bool(snapshot.get("camp_npcs", {}).get("has_attention", false))
	if neighbors_panel != null:
		neighbors_panel.present(snapshot)
	if courtyard_neighbors != null:
		courtyard_neighbors.present(snapshot)
	if storehouse_neighbors != null:
		storehouse_neighbors.present(snapshot)
	if teahouse_neighbors != null:
		teahouse_neighbors.present(snapshot)
	if active_drawer.is_empty() and is_visible_in_tree():
		maybe_play_welcome_ceremony()

	_sync_dock_buttons()
	_sync_preview_pills()
	_last_snapshot = {"camp": {"level": level}, "run_seed": snapshot.get("run_seed", 0)}
	for key in ["level_cap", "party_limit", "roster_limit", "job_limit"]:
		_last_snapshot[key] = snapshot.get(key, 0)
	_arrange()
	_arrange.call_deferred()


func _present_hub(snapshot: Dictionary) -> void:
	var hub: Dictionary = snapshot.get("camp_hub", {})
	_caravan_active = bool(hub.get("caravan_active", false))
	_caravan_offers_left = 0
	for offer in hub.get("caravan_offers", []):
		if offer is Dictionary and not bool(offer.get("bought", false)):
			_caravan_offers_left += 1
	if art != null and art.has_method("set_hub_state"):
		art.set_hub_state(hub)
	if active_drawer == "shop" and shop_panel != null and shop_panel.has_method("present"):
		shop_panel.present(snapshot)
	if courtyard_heroes != null:
		courtyard_heroes.present(hub.get("idle_heroes", []))
	_maybe_trigger_storehouse_spoils()


func _upgrade_benefits(snapshot: Dictionary) -> PackedStringArray:
	return CampManagementPresenter._upgrade_benefits(self, snapshot)


func _present_costs(snapshot: Dictionary, capped: bool) -> void:
	CampManagementPresenter._present_costs(self, snapshot, capped)


func _present_capacity(snapshot: Dictionary, capped := false) -> void:
	CampManagementPresenter._present_capacity(self, snapshot, capped)


func _present_visitors_status(snapshot: Dictionary) -> void:
	CampManagementPresenter._present_visitors_status(self, snapshot)


func _present_result(snapshot: Dictionary) -> void:
	CampManagementPresenter._present_result(self, snapshot)


func update_progress(progress: Dictionary) -> void:
	var frac := float(progress.get("fraction", 0))
	if _veranda_frac > 0.75 and frac < 0.25 and motion_enabled:
		_veranda_splash = 1.0
	_veranda_frac = clampf(frac, 0.0, 1.0)
	_veranda_splash = maxf(0.0, _veranda_splash - 0.08)
	_veranda_elapsed += 0.08
	overview.get_node("CampProgress").value = frac * 100.0
	var seconds := ceili(maxf(0.0, float(progress.get("remaining", 0))))
	overview.get_node("CampTimer").text = GameText.camp_ui("camp_management.update_progress.text") % seconds if seconds > 0 else GameText.camp_ui("camp_management.update_progress.text_2")
	if is_instance_valid(veranda_water_clock):
		veranda_water_clock.queue_redraw()
	if storehouse_stage != null:
		storehouse_stage.update_progress(frac)


func _next(level: int) -> String:
	return GameText.camp_ui("camp_management.next") % level if level > 0 else GameText.camp_ui("camp_management.next_2")


func present_materials(snapshot: Dictionary) -> void:
	CampManagementPresenter.present_materials(self, snapshot)


func _sync_storehouse_bay_hover(focused: String) -> void:
	CampManagementPresenter._sync_storehouse_bay_hover(self, focused)


func _refresh_ledger_popover() -> void:
	CampManagementPresenter._refresh_ledger_popover(self)


func _number(value: int) -> String:
	return UI.Resources.exact(value)


func _focusable(control: Control, ring_color := Color("d6b87b")) -> void:
	control.focus_mode = Control.FOCUS_ALL
	control.focus_entered.connect(control.queue_redraw)
	control.focus_exited.connect(control.queue_redraw)
	control.draw.connect(func():
		if control.has_focus() and UI.is_keyboard_focus_visible():
			control.draw_rect(Rect2(Vector2.ZERO, control.size).grow(1), ring_color, false, 1))


func _resource(symbol: String, value: String, caption: String, available: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 22.0
	row.add_theme_constant_override("separation", 5)
	var icon := UI.icon_rect(symbol, 18)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := Label.new()
	label.text = value
	label.theme_type_variation = "BodyLabel"
	# Keep the full font metrics in the resource row instead of the compact body spacing.
	var amount_font := UI.Typography.BODY.duplicate() as FontVariation
	amount_font.spacing_top = 0
	amount_font.spacing_bottom = 0
	label.add_theme_font_override("font", amount_font)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", ESTATE_IVORY if available else ESTATE_ALERT)
	row.add_child(label)
	if not caption.is_empty():
		var text := Label.new()
		text.theme_type_variation = "CaptionLabel"
		text.text = caption
		text.add_theme_color_override("font_color", ESTATE_SAND)
		row.add_child(text)
	return row


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	art.set_motion_enabled(enabled)
	if storehouse_stage != null:
		storehouse_stage.set_motion_enabled(enabled)
	if teahouse_stage != null:
		teahouse_stage.set_motion_enabled(enabled)
	if recruit_dossier != null:
		recruit_dossier.set_motion_enabled(enabled)
	if shop_panel != null and shop_panel.has_method("set_motion_enabled"):
		shop_panel.set_motion_enabled(enabled)
	if courtyard_heroes != null:
		courtyard_heroes.set_motion_enabled(enabled)
	if neighbors_panel != null:
		neighbors_panel.set_motion_enabled(enabled)
	if courtyard_neighbors != null:
		courtyard_neighbors.set_motion_enabled(enabled)
	if storehouse_neighbors != null:
		storehouse_neighbors.set_motion_enabled(enabled)
	if teahouse_neighbors != null:
		teahouse_neighbors.set_motion_enabled(enabled)
	if welcome_ceremony != null:
		welcome_ceremony.set_motion_enabled(enabled)
	if backdrop != null:
		backdrop.set_motion_enabled(enabled and not is_full_interior_open())
	for holder in courtyard_visitors.get_children():
		if holder.get_child_count() > 0 and holder.get_child(0).has_method("set_motion_enabled"):
			holder.get_child(0).set_motion_enabled(enabled)
	preload("res://scripts/views/camp/camp_texture_motion.gd").apply(self, enabled)
	if not enabled:
		var pending := _pending_room if transition_active else ""
		if _transition_tween != null:
			_transition_tween.kill()
			_transition_tween = null
		if _recruit_drawer_tween != null:
			_recruit_drawer_tween.kill()
			_recruit_drawer_tween = null
		if _shift_tween != null:
			_shift_tween.kill()
			_shift_tween = null
		if _veranda_splash_tween != null:
			_veranda_splash_tween.kill()
			_veranda_splash_tween = null
		_veranda_splash = 0.0
		_scroll_stamp_alpha = 0.0
		if is_instance_valid(_scroll_stamp_overlay):
			_scroll_stamp_overlay.queue_redraw()
		var was_transition := transition_active
		transition_active = false
		_pending_room = ""
		if transition_veil != null:
			transition_veil.visible = false
		stage.scale = Vector2.ONE
		stage.pivot_offset = Vector2.ZERO
		if was_transition:
			_apply_room_state(pending, active_drawer, false)
		for tween in _capacity_tweens:
			tween.kill()
		_capacity_tweens.clear()
		for tile in capacity_grid.get_children():
			tile.self_modulate = Color.WHITE


func _arrange() -> void:
	if not is_node_ready() or _arranging:
		return
	_arranging = true

	# Fixed 1120x700 management window layout (zero compact/narrow window branches!)
	# Edge-to-edge Weathered Cedar Wooden Veranda (縁側) flush along the bottom edge of Courtyard
	veranda_dock.offset_left = 0.0
	veranda_dock.offset_right = 0.0
	veranda_dock.offset_top = -62.0
	veranda_dock.offset_bottom = 0.0

	# Courtyard Overview HUD cleanly balanced between sky top-left and cedar veranda bottom
	overview.get_node("Identity").offset_left = 22.0
	overview.get_node("Identity").offset_top = 18.0
	overview.get_node("Income").offset_left = 24.0
	overview.get_node("Income").offset_top = -46.0
	overview.get_node("Income").offset_bottom = -16.0
	overview.get_node("CampProgress").offset_left = 24.0
	overview.get_node("CampProgress").offset_top = -18.0
	overview.get_node("CampProgress").offset_bottom = -12.0
	overview.get_node("CampTimer").anchor_left = 1.0
	overview.get_node("CampTimer").anchor_right = 1.0
	overview.get_node("CampTimer").offset_left = -416.0
	overview.get_node("CampTimer").offset_right = -268.0
	overview.get_node("CampTimer").offset_top = -41.0
	overview.get_node("CampTimer").offset_bottom = -21.0
	overview.get_node("CampTimer").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Main Hall right protruding wooden-roller washi scroll (snug content-hugging height with balanced top/bottom margins!)
	var reason_lbl: RichTextLabel = expansion.get_node_or_null("CampReason")
	if reason_lbl != null and reason_lbl.visible and reason_lbl.get_parsed_text().strip_edges().is_empty():
		reason_lbl.visible = false
	var avail_h := maxf(240.0, size.y - 64.0) if size.y > 100.0 else 636.0
	var hdr_h := 48.0
	if _scroll_hdr_col != null:
		hdr_h = 0.0
		var h_vis := 0
		var h_sep := float(_scroll_hdr_col.get_theme_constant("separation"))
		for ch in _scroll_hdr_col.get_children():
			if ch is Control and (ch as Control).visible:
				hdr_h += (ch as Control).get_combined_minimum_size().y
				h_vis += 1
		if h_vis > 1:
			hdr_h += h_sep * float(h_vis - 1)
		hdr_h = maxf(hdr_h, _scroll_hdr_col.get_combined_minimum_size().y)
	var exp_h := 0.0
	if expansion != null:
		var vis_children := 0
		var sep := float(expansion.get_theme_constant("separation"))
		for ch in expansion.get_children():
			if ch is Control and (ch as Control).visible:
				var ch_h: float = (ch as Control).get_combined_minimum_size().y
				if ch is HFlowContainer:
					var flow_rows := maxi(1, ceili(float(ch.get_child_count()) / 4.0))
					var row_h := maxf(18.0, ch.get_combined_minimum_size().y / float(flow_rows))
					ch_h = float(flow_rows) * row_h + float(maxi(0, flow_rows - 1)) * 6.0 if ch.get_child_count() > 0 else 0.0
				exp_h += ch_h
				vis_children += 1
		if vis_children > 1:
			exp_h += sep * float(vis_children - 1)
		exp_h = maxf(exp_h, 160.0)
	else:
		exp_h = 210.0
	var content_h := ceilf(30.0 + hdr_h + 8.0 + exp_h + 35.0)
	var main_h := clampf(content_h, 240.0, avail_h)
	var main_top := floorf(52.0 + (avail_h - main_h) * 0.5)
	drawer.anchor_left = 1.0
	drawer.anchor_right = 1.0
	drawer.anchor_top = 0.0
	drawer.anchor_bottom = 0.0
	drawer.offset_left = -MAIN_HALL_DRAWER_W - 14.0
	drawer.offset_right = -14.0
	drawer.offset_top = main_top
	drawer.offset_bottom = main_top + main_h

	if active_drawer == "expansion":
		art.center_shift_x = -MAIN_HALL_DRAWER_W * 0.50

	_apply_recruit_drawer_progress(_recruit_drawer_t)
	_sync_backdrop_horizon()
	_layout_stage_objects()
	_layout_storehouse_overlays()
	_arranging = false


func _draw_veranda_deck() -> void:
	CampManagementCanvas.draw_veranda_deck(self)


func _draw_main_hall_scroll_rollers() -> void:
	CampManagementCanvas.draw_main_hall_scroll_rollers(self)


func _draw_veranda_water_clock() -> void:
	CampManagementCanvas.draw_veranda_water_clock(self)


func _draw_scroll_seal_stamp() -> void:
	CampManagementCanvas.draw_scroll_seal_stamp(self)


func finish_session_reset(_snapshot: Dictionary) -> void:
	open_drawer("")


func snapshot_domains() -> Array[String]:
	return ["common", "roster", "materials", "bag", "shop", "neighbors", "hub", "metal_clock"]


func present_snapshot(snapshot: Dictionary, context: Dictionary) -> void:
	LobbyPresenter.present(self, snapshot)
	present_materials(snapshot)
	var button: Button = expansion.get_node("CampUpgrade")
	var reason: RichTextLabel = expansion.get_node("CampReason")
	var action: Dictionary = snapshot.camp.action
	button.disabled = not action.ok
	button.tooltip_text = str(action.reason)
	reason.text = str(action.reason)
	set_offline_reward(context.get("offline_reward", {}))
	present(snapshot)
	update_progress(context.get("camp_progress", {}))


func apply_environment_context(env: Dictionary) -> void:
	set_environment(env.daylight, int(env.season), float(env.sky_z), float(env.wind),
		float(env.minute), int(env.weather), float(env.rain_rate), float(env.snow_rate),
		float(env.snow_depth), float(env.wetness), env.storm, float(env.moon_phase),
		env.phenomena_vec, env.celestial_vec, float(env.frost))
	if not env.npc_env.is_empty():
		set_npc_env_context(env.daylight, env.npc_env, int(env.season))
	set_occasion(String(env.festival_id), String(env.event_id), String(env.term_decor))
