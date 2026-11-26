extends Control
## Immersive 3-Building Headquarters Courtyard & Full-Bleed Skeuomorphic Interiors (1120x700):
## - Courtyard Overview (""): 5-tier synced procedural Storehouse / Main Hall / Tea Pavilion + bottom VerandaDock
## - Main Hall ("expansion"): Courtyard spotlights HQ on left + dark-walnut wooden "本阵主殿" drawer on right
## - Storehouse ("store"): Full-bleed 1120x700 Kura interior with 8 diegetic cargo bays + wooden tally plaques + "账簿" popover
## - Tea House ("visitors"): Full-bleed 1120x700 panoramic Tea House with standing PixelActor candidates + click-to-slide "招贤帖" drawer
## - Unified top-left "庭院" back plaque + top-right 3-room wooden switcher ("库房" · "主殿" · "招贤") inside all 3 sub-views
## - Nested Esc handling & spatial shoji-screen transition animations respecting reduced motion

signal recruit_requested(hero_id: String)
signal inspect_requested(hero_id: String)
signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal sound_requested(kind: String)

const ResourceText = preload("res://scripts/views/resource_text.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const LevelBadge = preload("res://scripts/views/level_badge.gd")
const Data = preload("res://scripts/models/game_data.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const ProceduralBuildings = preload("res://scripts/views/camp_buildings_procedural.gd")
const StorehouseStage = preload("res://scripts/views/camp_storehouse_stage.gd")
const StorehouseBayContainer = preload("res://scripts/views/storehouse_bay_container.gd")
const TeahouseStage = preload("res://scripts/views/recruit_teahouse_stage.gd")
const RecruitDossier = preload("res://scripts/views/camp_recruit_dossier.gd")
const CraftButtons = preload("res://scripts/views/camp_craft_buttons.gd")
const CampNpcPanel = preload("res://scripts/views/camp_npc_panel.gd")

const ROOM_ORDER := {"store": 0, "expansion": 1, "visitors": 2, "neighbors": 3}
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

var active_drawer := ""
var selected_candidate_id := ""
var recruit_drawer_open := false
var ledger_open := false
var material_signature := ""
var cost_signature := ""
var visitor_stage_signature := ""
var motion_enabled := true
var last_transition_kind := ""
var transition_active := false

var _arranging := false
var _last_snapshot := {}
var _full_snapshot := {}
var _offline_reward := {}
var _can_expand := false
var _visitor_count := 0
var level_badge: HBoxContainer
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
var _mithril_full := false
var _pending_store_focus := ""
var _roster_full := false
var _roster_can_recruit := false
var veranda_water_clock: Control
var _veranda_frac := 0.0
var _veranda_splash := 0.0
var _veranda_splash_tween: Tween
var _veranda_elapsed := 0.0
var _veranda_yield_hovered := false
var _scroll_stamp_overlay: Control
var _scroll_stamp_alpha := 0.0
var main_hall_tier_label: Label

# Full-bleed sub-view controls & minimalist top wooden navigation
var room_top_bar: HBoxContainer
var back_to_courtyard_btn: Button
var ledger_btn: Button
var roster_cap_plaque: PanelContainer
var roster_cap_label: Label
var roster_cap_arrow: Label
var room_switcher: HBoxContainer
var room_switch_buttons := {} # "store" | "expansion" | "visitors" | "neighbors" -> Button
var neighbors_panel: CampNpcPanel
var neighbors_tab: Button

# Main Hall dark-walnut drawer chrome
var main_hall_header_sub: Label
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

# Full-bleed Tea House controls
var teahouse_view: Control
var teahouse_stage: TeahouseStage
var recruit_drawer_slot: Control
var recruit_dossier: RecruitDossier

# Spatial transition overlay
var transition_veil: Control

const SKY_IVORY := Color("fbf3e1")
const SKY_SAND := Color("e6dac0")
const SKY_GOLD := Color("f0d596")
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
	income_box.tooltip_text = "点击进入土藏库房查看库存与结算"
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

	# Interactive top-left Courtyard Identity ("草创营舍 LV 1"): click to step straight into Main Hall!
	var identity_box: Control = overview.get_node("Identity")
	identity_box.mouse_filter = Control.MOUSE_FILTER_STOP
	identity_box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for child in identity_box.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_box.mouse_entered.connect(func():
		identity_box.modulate = Color(1.06, 1.04, 0.96, 1.0))
	identity_box.mouse_exited.connect(func():
		identity_box.modulate = Color.WHITE)
	identity_box.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and active_drawer.is_empty():
			sound_requested.emit("wood")
			open_drawer("expansion"))

	# 2. Restyle Main Hall Right Drawer into Wooden-Roller Washi Scroll ("木轴普请卷轴") + Square Vermilion Seal!
	_build_main_hall_wood_drawer()

	# 3. Build Full-Bleed 1120x700 Kura Storehouse Interior + Diegetic Bay Tally Plaques + Ledger Popover
	_build_storehouse_interior()

	# 4. Build Full-Bleed 1120x700 Japanese Tea House Interior + Click-to-Slide Lacquer Folding Dossier
	_build_teahouse_interior()

	# 4b. Build Full-Bleed 1120x700 「邻里茶话」 Camp Neighbors Interaction Room
	_build_neighbors_interior()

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
		neighbors_tab.text = "邻里"
		neighbors_tab.toggle_mode = true
		neighbors_tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		neighbors_tab.tooltip_text = "拜访营地邻里与灵伴，寒暄赠礼增进情谊"
		neighbors_tab.pressed.connect(func():
			sound_requested.emit("wood")
			toggle_drawer("neighbors"))
		$VerandaDock/Bar/DockActions.add_child(neighbors_tab)

	# Keep scene ProgressBar updated under the hood, visually replaced by the bamboo water-clock on the cedar veranda!
	var progress_bar: ProgressBar = overview.get_node("CampProgress")
	progress_bar.visible = false

	# Courtyard level badge
	level_badge = LevelBadge.new()
	overview.get_node("Identity").add_child(level_badge)
	UI.Typography.apply(level_badge.number, &"display")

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

	for label in [overview.get_node("Boundary"), overview.get_node("CampIncome"), overview.get_node("CampTimer"), expansion.get_node("Benefit")]:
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
	# True Protruding Wooden-Roller Unrolled Washi Scroll ("真·出头木轴和纸普请卷轴"):
	# Protruding top & bottom cylindrical walnut rollers with brass end-caps (軸先) + handmade washi sheet (no box frame!).
	drawer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var scroll_pad := StyleBoxEmpty.new()
	scroll_pad.content_margin_left = 24.0
	scroll_pad.content_margin_right = 24.0
	scroll_pad.content_margin_top = 24.0
	scroll_pad.content_margin_bottom = 24.0
	drawer.add_theme_stylebox_override("panel", scroll_pad)
	drawer.draw.connect(_draw_main_hall_scroll_rollers)
	var drawer_body: VBoxContainer = $Drawer/Body
	drawer_body.add_theme_constant_override("separation", 8)

	# Scroll ink header directly on the top of the unrolled washi sheet (zero dark box frame!)
	var header_node: HBoxContainer = $Drawer/Body/DrawerHeader
	var hdr_col := VBoxContainer.new()
	hdr_col.name = "ScrollInkHeader"
	hdr_col.add_theme_constant_override("separation", 2)
	drawer_body.add_child(hdr_col)
	drawer_body.move_child(hdr_col, 0)
	header_node.reparent(hdr_col, false)

	drawer_title.text = "Lv.1 → 2"
	drawer_title.add_theme_color_override("font_color", ESTATE_IVORY)
	drawer_title.add_theme_font_size_override("font_size", 20)
	drawer_close.visible = false

	main_hall_tier_label = Label.new()
	main_hall_tier_label.name = "MainHallTier"
	main_hall_tier_label.theme_type_variation = "CaptionLabel"
	main_hall_tier_label.add_theme_color_override("font_color", UI.SEAL)
	main_hall_tier_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_node.add_child(main_hall_tier_label)

	main_hall_header_sub = Label.new()
	main_hall_header_sub.name = "MainHallSub"
	main_hall_header_sub.theme_type_variation = "CaptionLabel"
	main_hall_header_sub.add_theme_color_override("font_color", ESTATE_SAND)
	hdr_col.add_child(main_hall_header_sub)

	var ink_rule := ColorRect.new()
	ink_rule.custom_minimum_size = Vector2(0, 1)
	ink_rule.color = Color(0.45, 0.34, 0.22, 0.24)
	hdr_col.add_child(ink_rule)

	# Scroll body directly on the handmade washi sheet
	expansion_scroll.visible = true
	expansion.add_theme_constant_override("separation", 9)

	# Animated stamped vermilion "普请" seal mark overlaid on the scroll corner upon expansion
	_scroll_stamp_overlay = Control.new()
	_scroll_stamp_overlay.name = "ScrollSealStamp"
	_scroll_stamp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll_stamp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_stamp_overlay.draw.connect(_draw_scroll_seal_stamp)
	drawer.add_child(_scroll_stamp_overlay)

	expansion.get_node("NextLevel").add_theme_color_override("font_color", ESTATE_IVORY)
	expansion.get_node("Benefit").add_theme_color_override("font_color", ESTATE_SAND)
	expansion.get_node("CapacityHeading").text = "规模"
	expansion.get_node("CapacityHeading").add_theme_color_override("font_color", UI.SEAL)
	expansion.get_node("CostHeading").text = "资材"
	expansion.get_node("CostHeading").add_theme_color_override("font_color", UI.SEAL)
	expansion.get_node("CampReason").add_theme_color_override("default_color", ESTATE_ALERT)

	# Keep LevelTransition node cleanly hidden (scroll header already displays Lv.X → Y once!)
	var transition := HBoxContainer.new()
	transition.name = "LevelTransition"
	transition.visible = false
	expansion.add_child(transition)
	expansion.move_child(transition, expansion.get_node("NextLevel").get_index() + 1)
	next_badge = LevelBadge.new()
	transition.add_child(next_badge)

	# Unified 2x2 capacity grid styled with recessed bamboo_slot inlays (NO tiny crowded LV badge on Training!)
	training_badge = LevelBadge.new()
	training_badge.visible = false
	capacity_grid.get_node("Training/Body").add_child(training_badge)
	capacity_grid.get_node("Training/Body/Value").show()
	for tile in capacity_grid.get_children():
		tile.add_theme_stylebox_override("panel", UI.padded_ornament("ebe0ca", "966e46", 9.0, 6.0, "panel", false, "bamboo_slot"))
		tile.get_node("Body").add_theme_constant_override("separation", 6)
		var caption: RichTextLabel = tile.get_node("Body/Caption")
		caption.apply_role(&"caption")
		caption.add_theme_color_override("default_color", ESTATE_SAND)
		var value_label: Label = tile.get_node("Body/Value")
		UI.Typography.apply(value_label, &"section")
		value_label.add_theme_color_override("font_color", ESTATE_IVORY)
		_focusable(tile, ESTATE_GOLD)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		for child in tile.find_children("*", "Control", true, false):
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if String(tile.name) == "Roster":
			tile.mouse_entered.connect(func():
				if _roster_can_recruit:
					tile.add_theme_stylebox_override("panel", UI.padded_ornament("f2e8d4", "b08354", 9.0, 6.0, "panel", false, "bamboo_slot")))
			tile.mouse_exited.connect(func():
				tile.add_theme_stylebox_override("panel", UI.padded_ornament("ebe0ca", "966e46", 9.0, 6.0, "panel", false, "bamboo_slot")))
			tile.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _roster_can_recruit:
					sound_requested.emit("wood")
					open_drawer("visitors"))

	# Physical Hand-Carved Vermilion Hanko Seal ("手雕朱文落款印 · 扩建") & Military Edict ("墨印军令签") on scroll!
	var upgrade_btn: Button = expansion.get_node("CampUpgrade")
	var expedition_btn: Button = expansion.get_node("Expedition")
	expansion.move_child(upgrade_btn, expansion.get_child_count() - 1)
	expansion.move_child(expedition_btn, expansion.get_child_count() - 1)
	upgrade_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	upgrade_btn.custom_minimum_size = Vector2(124, 40)
	upgrade_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	upgrade_btn.set_meta("ui_custom_feedback", true)
	CraftButtons.style_hanko_seal(upgrade_btn)
	expedition_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	expedition_btn.custom_minimum_size = Vector2(168, 40)
	expedition_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	expedition_btn.set_meta("ui_custom_feedback", true)
	CraftButtons.style_expedition_edict(expedition_btn)
	UI.button_icon(expedition_btn, "map", 16)
	for tile in capacity_grid.get_children():
		var ic := tile.get_node_or_null("Body/Icon")
		if ic != null:
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	visitors_panel.visible = false
	store_panel.visible = false


func _build_storehouse_interior() -> void:
	# Full-bleed 1120x700 Kura Storehouse container
	storehouse_view = Control.new()
	storehouse_view.name = "StorehouseView"
	storehouse_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	storehouse_view.visible = false
	storehouse_view.clip_contents = true
	add_child(storehouse_view)

	storehouse_stage = StorehouseStage.new()
	storehouse_stage.name = "StorehouseStage"
	storehouse_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	storehouse_stage.shelf_selected.connect(_on_shelf_selected)
	storehouse_stage.bay_hovered.connect(_sync_storehouse_bay_hover)
	storehouse_stage.cart_interacted.connect(func(): sound_requested.emit("wood"))
	storehouse_stage.doorway_exit_requested.connect(func():
		sound_requested.emit("wood")
		open_drawer(""))
	storehouse_view.add_child(storehouse_stage)

	# Replace old HFlowContainer materials with our custom diegetic Container mounted directly onto the 7 Kura shelves!
	var legacy_materials := $Drawer/Body/StorePanel/Scroll/Materials
	if legacy_materials != null:
		legacy_materials.visible = false
	var bay_container := StorehouseBayContainer.new()
	bay_container.name = "Materials"
	bay_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	bay_container.rect_provider = func(res_id: String) -> Rect2:
		return storehouse_stage.plaque_rect(res_id)
	storehouse_view.add_child(bay_container)
	materials = bay_container

	# Matching diegetic wooden tally plaque for Gold Coffer bay (kept outside `materials` so `materials` has strictly 7 children)
	gold_plaque = _create_bay_plaque("gold", "金币")
	gold_plaque.name = "GoldBayPlaque"
	storehouse_view.add_child(gold_plaque)

	# Keep old ShowOfflineButton hidden (replaced by top-left "账簿" wooden plaque popover!)
	var old_offline: Button = store_panel.get_node("TopBar/ShowOfflineButton")
	old_offline.visible = false

	# Dismiss backdrop + sleek Dark-Walnut Wooden "账簿" Popover
	ledger_dismiss = Control.new()
	ledger_dismiss.name = "LedgerDismiss"
	ledger_dismiss.set_anchors_preset(Control.PRESET_FULL_RECT)
	ledger_dismiss.visible = false
	ledger_dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	ledger_dismiss.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			set_ledger_open(false))
	storehouse_view.add_child(ledger_dismiss)

	ledger_popover = PanelContainer.new()
	ledger_popover.name = "LedgerPopover"
	ledger_popover.visible = false
	ledger_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	ledger_popover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ledger_popover.custom_minimum_size = Vector2(328.0, 0.0)
	ledger_popover.add_theme_stylebox_override("panel", UI.padded_ornament("3b291cf7", "8c6645", 10.0, 10.0, "panel", false, "wood_drawer"))
	storehouse_view.add_child(ledger_popover)

	var pop_col := VBoxContainer.new()
	pop_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pop_col.add_theme_constant_override("separation", 8)
	ledger_popover.add_child(pop_col)

	# Single-frame dark-walnut header directly on the outer folder (zero nested inner plaque box!)
	var pop_hdr_pad := MarginContainer.new()
	pop_hdr_pad.add_theme_constant_override("margin_left", 4)
	pop_hdr_pad.add_theme_constant_override("margin_right", 2)
	pop_hdr_pad.add_theme_constant_override("margin_top", 1)
	pop_hdr_pad.add_theme_constant_override("margin_bottom", 1)
	pop_col.add_child(pop_hdr_pad)
	var pop_hdr_row := HBoxContainer.new()
	pop_hdr_pad.add_child(pop_hdr_row)
	var pop_title := Label.new()
	pop_title.text = "库房账簿"
	pop_title.theme_type_variation = "SectionLabel"
	pop_title.add_theme_color_override("font_color", WOOD_IVORY)
	pop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_hdr_row.add_child(pop_title)
	var pop_close := Button.new()
	pop_close.text = "×"
	pop_close.custom_minimum_size = Vector2(24, 24)
	pop_close.focus_mode = Control.FOCUS_NONE
	pop_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	CraftButtons.style_quiet_close(pop_close)
	pop_close.pressed.connect(func(): set_ledger_open(false))
	pop_hdr_row.add_child(pop_close)

	var pop_sheet := PanelContainer.new()
	pop_sheet.add_theme_stylebox_override("panel", UI.padded_ornament("f3ebd7", "9c734b", 10.0, 9.0, "panel", false, "washi_inlay"))
	pop_col.add_child(pop_sheet)

	ledger_body = VBoxContainer.new()
	ledger_body.add_theme_constant_override("separation", 7)
	pop_sheet.add_child(ledger_body)

	ledger_summary_label = Label.new()
	ledger_summary_label.theme_type_variation = "CaptionLabel"
	ledger_summary_label.add_theme_color_override("font_color", ESTATE_SAND)
	ledger_summary_label.custom_minimum_size = Vector2(288.0, 0.0)
	ledger_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ledger_body.add_child(ledger_summary_label)

	ledger_entries_box = VBoxContainer.new()
	ledger_entries_box.add_theme_constant_override("separation", 4)
	ledger_body.add_child(ledger_entries_box)

	storehouse_stage.resized.connect(_layout_storehouse_overlays)


func _build_teahouse_interior() -> void:
	teahouse_view = Control.new()
	teahouse_view.name = "TeahouseView"
	teahouse_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	teahouse_view.visible = false
	teahouse_view.clip_contents = true
	add_child(teahouse_view)

	teahouse_stage = TeahouseStage.new()
	teahouse_stage.name = "TeahouseStage"
	teahouse_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	teahouse_stage.candidate_clicked.connect(_on_teahouse_candidate_clicked)
	teahouse_stage.empty_clicked.connect(_on_teahouse_empty_clicked)
	teahouse_stage.prop_interacted.connect(func(kind: String): sound_requested.emit(kind))
	teahouse_stage.doorway_exit_requested.connect(func(): open_drawer(""))
	teahouse_view.add_child(teahouse_stage)

	# Right slide-out container for dark-walnut "招贤帖" drawer
	recruit_drawer_slot = Control.new()
	recruit_drawer_slot.name = "RecruitDrawerSlot"
	recruit_drawer_slot.visible = false
	recruit_drawer_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	teahouse_view.add_child(recruit_drawer_slot)

	recruit_dossier = RecruitDossier.new()
	recruit_dossier.name = "CandidateDossier"
	recruit_dossier.set_anchors_preset(Control.PRESET_FULL_RECT)
	recruit_dossier.recruit_requested.connect(_on_teahouse_recruit_requested)
	recruit_dossier.expansion_requested.connect(func():
		sound_requested.emit("wood")
		open_drawer("expansion"))
	recruit_dossier.material_requested.connect(_jump_to_storehouse_bay)
	recruit_dossier.cycle_requested.connect(step_teahouse_candidate)
	recruit_dossier.close_requested.connect(func(): set_recruit_drawer_open(false, true))
	recruit_drawer_slot.add_child(recruit_dossier)


func _build_neighbors_interior() -> void:
	neighbors_panel = CampNpcPanel.new()
	neighbors_panel.name = "NeighborsPanel"
	neighbors_panel.visible = false
	neighbors_panel.interact_requested.connect(func(npc_id: String, verb: String):
		npc_interact_requested.emit(npc_id, verb))
	neighbors_panel.codex_jump_requested.connect(func(npc_id: String):
		npc_codex_requested.emit(npc_id))
	neighbors_panel.sound_requested.connect(func(kind: String):
		sound_requested.emit(kind))
	add_child(neighbors_panel)


func open_neighbor(npc_id: String) -> void:
	if neighbors_panel != null and not npc_id.is_empty():
		neighbors_panel.select_npc(npc_id)
	open_drawer("neighbors")


func apply_npc_feedback(result: Dictionary) -> void:
	if neighbors_panel != null:
		neighbors_panel.apply_interaction_feedback(result)


func _build_room_top_bar() -> void:
	room_top_bar = HBoxContainer.new()
	room_top_bar.name = "RoomTopBar"
	room_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	room_top_bar.offset_left = 14.0
	room_top_bar.offset_top = 10.0
	room_top_bar.offset_right = -14.0
	room_top_bar.offset_bottom = 48.0
	room_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_top_bar.add_theme_constant_override("separation", 8)
	room_top_bar.visible = false
	add_child(room_top_bar)

	# Top-left: Left-chamfered cedar gate-pass ("左削归庭通行札 · 庭院" — silhouette alone conveys return, zero duplicate icon!)
	back_to_courtyard_btn = _create_wood_nav_button("BackToCourtyard", "庭院", "返回本阵庭院（Esc）")
	back_to_courtyard_btn.custom_minimum_size = Vector2(72, 32)
	back_to_courtyard_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	CraftButtons.style_return_pass(back_to_courtyard_btn)
	back_to_courtyard_btn.pressed.connect(func():
		sound_requested.emit("wood")
		open_drawer(""))
	room_top_bar.add_child(back_to_courtyard_btn)

	# Storehouse-only top-left stab-bound ledger tag ("和缀书脊账簿札 · 账簿" — spine alone conveys book, zero duplicate icon!)
	ledger_btn = _create_wood_nav_button("LedgerButton", "账簿", "查看离线与入库结算记录")
	ledger_btn.custom_minimum_size = Vector2(72, 32)
	ledger_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	CraftButtons.style_ledger_tag(ledger_btn, false)
	ledger_btn.visible = false
	ledger_btn.pressed.connect(func():
		sound_requested.emit("paper")
		set_ledger_open(not ledger_open))
	room_top_bar.add_child(ledger_btn)

	# Tea House-only minimal roster cap plaque ("3/4" / "4/4 ›" — matching stepped cedar, zero old corner-dot clutter!)
	roster_cap_plaque = PanelContainer.new()
	roster_cap_plaque.name = "RosterCapPlaque"
	roster_cap_plaque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	roster_cap_plaque.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	roster_cap_plaque.custom_minimum_size = Vector2(0, 32)
	roster_cap_plaque.mouse_filter = Control.MOUSE_FILTER_STOP
	CraftButtons.style_cap_plaque(roster_cap_plaque, false)
	roster_cap_plaque.visible = false
	roster_cap_plaque.mouse_entered.connect(func():
		if _roster_full:
			CraftButtons.style_cap_plaque(roster_cap_plaque, true))
	roster_cap_plaque.mouse_exited.connect(func():
		CraftButtons.style_cap_plaque(roster_cap_plaque, false))
	roster_cap_plaque.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _roster_full:
			sound_requested.emit("wood")
			open_drawer("expansion"))
	room_top_bar.add_child(roster_cap_plaque)

	var cap_row := HBoxContainer.new()
	cap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_row.add_theme_constant_override("separation", 5)
	roster_cap_plaque.add_child(cap_row)
	var cap_icon := TextureRect.new()
	cap_icon.texture = UI.icon("member")
	cap_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cap_icon.custom_minimum_size = Vector2(15, 15)
	cap_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cap_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cap_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_row.add_child(cap_icon)
	roster_cap_label = Label.new()
	roster_cap_label.name = "RosterCapValue"
	roster_cap_label.theme_type_variation = "CaptionLabel"
	roster_cap_label.add_theme_color_override("font_color", WOOD_IVORY)
	roster_cap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_row.add_child(roster_cap_label)
	roster_cap_arrow = Label.new()
	roster_cap_arrow.name = "RosterCapArrow"
	roster_cap_arrow.text = "›"
	roster_cap_arrow.theme_type_variation = "CaptionLabel"
	roster_cap_arrow.add_theme_color_override("font_color", Color("f4b094"))
	roster_cap_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roster_cap_arrow.visible = false
	cap_row.add_child(roster_cap_arrow)

	# Reparent `swap` (game.lobby_header) right into Tea House top-left bar as a clean stepped cedar tag!
	swap.reparent(room_top_bar, false)
	swap.visible = false
	swap.custom_minimum_size = Vector2(104, 32)
	swap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	swap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	swap.focus_mode = Control.FOCUS_ALL
	swap.set_meta("ui_custom_feedback", true)
	CraftButtons.style_refresh_tag(swap)
	swap.pressed.connect(func():
		sound_requested.emit("paper")
		if teahouse_stage != null:
			teahouse_stage.play_refresh_sway())

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_top_bar.add_child(spacer)

	# Top-right: Unified cedar eave rail + 3 hanging wooden name-tags ("檐下悬木名札：库房 · 主殿 · 招贤")!
	room_switcher = HBoxContainer.new()
	room_switcher.name = "RoomSwitcher"
	room_switcher.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_switcher.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	room_switcher.add_theme_constant_override("separation", 7)
	room_switcher.draw.connect(func(): CraftButtons.draw_eave_rail(room_switcher))
	room_top_bar.add_child(room_switcher)

	for spec in [
		["store", "库房", "前往土藏库房"],
		["expansion", "主殿", "前往本阵主殿"],
		["visitors", "招贤", "前往招贤茶寮"],
		["neighbors", "邻里", "前往邻里茶话"],
	]:
		var key: String = spec[0]
		var btn := _create_wood_nav_button("RoomSwitch_" + key, spec[1], spec[2])
		btn.custom_minimum_size = Vector2(72, 34)
		btn.toggle_mode = true
		CraftButtons.style_eave_tag(btn, false)
		btn.pressed.connect(func():
			sound_requested.emit("wood")
			toggle_drawer(key))
		room_switcher.add_child(btn)
		room_switch_buttons[key] = btn
		if key == "expansion":
			_switcher_expand_dot = _create_vermilion_dot("SwitcherExpandDot")
			btn.add_child(_switcher_expand_dot)
			_switcher_expand_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			_switcher_expand_dot.offset_left = -10.0
			_switcher_expand_dot.offset_top = 6.0
			_switcher_expand_dot.offset_right = -4.0
			_switcher_expand_dot.offset_bottom = 12.0
		elif key == "store":
			_switcher_mithril_dot = _create_azure_dot("SwitcherMithrilDot")
			btn.add_child(_switcher_mithril_dot)
			_switcher_mithril_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			_switcher_mithril_dot.offset_left = -10.0
			_switcher_mithril_dot.offset_top = 6.0
			_switcher_mithril_dot.offset_right = -4.0
			_switcher_mithril_dot.offset_bottom = 12.0


func _create_vermilion_dot(node_name: String) -> Control:
	var dot := Control.new()
	dot.name = node_name
	dot.custom_minimum_size = Vector2(6, 6)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	dot.draw.connect(func():
		dot.draw_rect(Rect2(0.0, 0.0, 6.0, 6.0), Color("36130e"))
		dot.draw_rect(Rect2(1.0, 1.0, 4.0, 4.0), Color("d94832"))
		dot.draw_rect(Rect2(1.0, 1.0, 2.0, 1.0), Color("f7d98c")))
	return dot


func _create_azure_dot(node_name: String) -> Control:
	var dot := Control.new()
	dot.name = node_name
	dot.custom_minimum_size = Vector2(6, 6)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	dot.draw.connect(func():
		dot.draw_rect(Rect2(0.0, 0.0, 6.0, 6.0), Color("13273d"))
		dot.draw_rect(Rect2(1.0, 1.0, 4.0, 4.0), Color("6bb8e8"))
		dot.draw_rect(Rect2(1.0, 1.0, 2.0, 1.0), Color("e6f7ff")))
	return dot


func _build_preview_bar() -> void:
	# Single restrained wooden flip-tag ("蓝图" ↔ "现貌") — eliminates dual-button clutter & auto-hides at max tier!
	preview_bar = HBoxContainer.new()
	preview_bar.name = "PreviewBar"
	preview_bar.add_theme_constant_override("separation", 6)
	preview_bar.visible = false
	add_child(preview_bar)
	preview_current_btn = _create_wood_nav_button("PreviewCurrent", "现貌", "查看当前建筑实景")
	preview_current_btn.visible = false
	preview_current_btn.pressed.connect(func(): _set_hall_preview(false))
	preview_bar.add_child(preview_current_btn)
	preview_next_btn = _create_wood_nav_button("PreviewNext", "蓝图", "查看下阶普请蓝图（也可直接点击主殿或按 Tab）")
	preview_next_btn.custom_minimum_size = Vector2(92, 30)
	preview_next_btn.pressed.connect(func():
		var next_bp := art != null and not bool(art.blueprint_active)
		_set_hall_preview(next_bp))
	preview_bar.add_child(preview_next_btn)
	_sync_preview_pills()


func _create_wood_nav_button(node_name: String, label_text: String, tip: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.theme_type_variation = "CaptionLabel"
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("ui_custom_feedback", true)
	btn.text = label_text
	btn.tooltip_text = tip
	btn.add_theme_font_size_override("font_size", 12)
	_style_wood_plaque_button(btn)
	return btn


func _style_wood_plaque_button(btn: Button, active := false) -> void:
	if btn == swap:
		CraftButtons.style_refresh_tag(btn)
		return
	if btn == ledger_btn:
		CraftButtons.style_ledger_tag(btn, active)
		return
	if btn == back_to_courtyard_btn:
		CraftButtons.style_return_pass(btn)
		return
	if btn == preview_next_btn:
		CraftButtons.style_blueprint_tag(btn, active)
		return
	for v in room_switch_buttons.values():
		if v == btn:
			CraftButtons.style_eave_tag(btn, active)
			return
	CraftButtons.style_eave_tag(btn, active)


func _build_courtyard_hotspots() -> void:
	for entry in [
		["expansion", "本阵主殿", "点击进入主殿"],
		["store", "土藏库房", "点击进入库房"],
		["visitors", "招贤茶寮", "点击进入茶寮"],
	]:
		var key: String = entry[0]
		var btn := Button.new()
		btn.name = "Hotspot_" + key
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.tooltip_text = entry[2]
		btn.set_meta("ui_custom_feedback", true)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		# Carved dark-walnut hanging eave wooden plaque (垂木牌 / 木札) with warm ivory serif text
		var tag := Label.new()
		tag.name = "Plaque"
		tag.text = entry[1]
		tag.theme_type_variation = "CaptionLabel"
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_color_override("font_color", Color("f7ecd4"))
		tag.add_theme_stylebox_override("normal", UI.padded_ornament("422e1ff2", "8c6645", 10.0, 3.0, "panel", false, "wood_plaque"))
		tag.modulate.a = 0.94
		btn.add_child(tag)
		if key == "expansion":
			_courtyard_expand_dot = _create_vermilion_dot("CourtyardExpandDot")
			tag.add_child(_courtyard_expand_dot)
			_courtyard_expand_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			_courtyard_expand_dot.offset_left = -8.0
			_courtyard_expand_dot.offset_top = 2.0
			_courtyard_expand_dot.offset_right = -2.0
			_courtyard_expand_dot.offset_bottom = 8.0
		elif key == "store":
			_courtyard_mithril_dot = _create_azure_dot("CourtyardMithrilDot")
			tag.add_child(_courtyard_mithril_dot)
			_courtyard_mithril_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			_courtyard_mithril_dot.offset_left = -8.0
			_courtyard_mithril_dot.offset_top = 2.0
			_courtyard_mithril_dot.offset_right = -2.0
			_courtyard_mithril_dot.offset_bottom = 8.0
		btn.mouse_entered.connect(func():
			art.hovered_zone = key
			tag.add_theme_color_override("font_color", Color("fae29c"))
			tag.modulate.a = 1.0)
		btn.mouse_exited.connect(func():
			if art.hovered_zone == key:
				art.hovered_zone = ""
			tag.add_theme_color_override("font_color", Color("f7ecd4"))
			tag.modulate.a = 0.92)
		btn.pressed.connect(func():
			sound_requested.emit("wood")
			toggle_drawer(key))
		hotspots.add_child(btn)
		_hotspot_buttons[key] = btn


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
			var prop0: String = art.hit_courtyard_prop(mm0.position)
			stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not prop0.is_empty() else Control.CURSOR_ARROW
			stage.tooltip_text = ""
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mb0 := event as InputEventMouseButton
			var prop_hit: String = art.hit_courtyard_prop(mb0.position)
			if not prop_hit.is_empty():
				art.trigger_courtyard_prop(prop_hit)
				sound_requested.emit("wood" if prop_hit == "tsukubai" else "paper")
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
		stage.tooltip_text = ("点击切回实景" if bool(art.blueprint_active) else "点击查看下阶普请蓝图") if (over_hall and has_next) else ""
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
	_veranda_splash_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_veranda_splash_tween.tween_method(func(v: float):
		_veranda_splash = v
		if is_instance_valid(veranda_water_clock):
			veranda_water_clock.queue_redraw(), 1.0, 0.0, 0.55)


func _input(event: InputEvent) -> void:
	var win := get_window()
	if not is_visible_in_tree() or (win != null and not win.visible):
		return
	# Universal Right-Click = Contextual 1-level Back (closes popover/dossier or cancels transition, then returns to Courtyard!)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and (not active_drawer.is_empty() or transition_active):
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
			var order := ["store", "expansion", "visitors"]
			var target: String
			if active_drawer.is_empty():
				target = "store" if step < 0 else "visitors"
			else:
				var idx := order.find(active_drawer)
				target = order[posmod(idx + step, order.size())]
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
	preview_next_btn.text = "现貌" if is_bp else "蓝图"
	preview_next_btn.tooltip_text = "切回当前实景（也可直接点击主殿）" if is_bp else "查看下阶普请蓝图（也可直接点击主殿）"
	_style_wood_plaque_button(preview_next_btn, is_bp)


func _on_shelf_selected(res_id: String) -> void:
	if storehouse_stage != null and storehouse_stage.is_bay_inactive(res_id):
		sound_requested.emit("paper")
		open_drawer("visitors")
		return
	sound_requested.emit("chime" if res_id in ["gold", "dust", "metal"] else "wood")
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
	if backdrop != null:
		backdrop.set_environment(env_daylight, env_season, env_mist, env_rain, env_snow, env_snow_depth, env_wetness, env_storm, env_wind, env_moon_phase, env_phenomena, env_celestial, env_frost)
	if neighbors_panel != null:
		neighbors_panel.set_environment(env_daylight)


func is_drawer_open() -> bool:
	return not active_drawer.is_empty()


func is_full_interior_open() -> bool:
	return active_drawer in ["store", "visitors", "neighbors"]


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
	# Nested Esc: close sub-popover / candidate drawer first; second Esc returns to Courtyard!
	if active_drawer == "store" and ledger_open:
		set_ledger_open(false)
		sound_requested.emit("paper")
		return true
	if active_drawer == "visitors" and recruit_drawer_open:
		set_recruit_drawer_open(false, true)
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
		_recruit_drawer_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_recruit_drawer_tween.tween_method(_apply_recruit_drawer_progress, _recruit_drawer_t, target_t, 0.22)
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
	if recruit_drawer_slot != null and size.x > 40.0:
		var slide_offset := (1.0 - _recruit_drawer_t) * (RECRUIT_DRAWER_W + 24.0)
		var avail_h := maxf(240.0, size.y - 64.0)
		var drawer_h := minf(344.0, avail_h)
		var top_y := floorf(52.0 + (avail_h - drawer_h) * 0.5)
		recruit_drawer_slot.position = Vector2(size.x - RECRUIT_DRAWER_W - 14.0 + slide_offset, top_y)
		recruit_drawer_slot.size = Vector2(RECRUIT_DRAWER_W, drawer_h)
		recruit_drawer_slot.modulate.a = clampf(0.15 + _recruit_drawer_t * 0.85, 0.0, 1.0)
	if teahouse_stage != null:
		teahouse_stage.set_drawer_transition(_recruit_drawer_t, RECRUIT_DRAWER_W + 18.0, recruit_drawer_open)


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
	sound_requested.emit("chime")
	if teahouse_stage != null:
		teahouse_stage.play_recruit_celebration(hero_id, h_name)
	recruit_requested.emit(hero_id)


func open_drawer(tab: String) -> void:
	if not is_node_ready():
		active_drawer = tab
		return
	var prev := active_drawer
	var next := tab if tab in ["expansion", "visitors", "store", "neighbors"] else ""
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
	if prev.is_empty() and next in ["store", "visitors", "neighbors"]:
		kind = "courtyard_to_interior"
	elif prev in ["store", "visitors", "neighbors"] and next.is_empty():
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

	var can_animate := motion_enabled and is_visible_in_tree() and size.x > 80.0 and size.y > 80.0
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

	_transition_tween = create_tween()
	if kind == "courtyard_to_interior":
		# 1. Brief doorway zoom toward clicked building (~0.13s) + shoji screen closing (~0.12s)
		var target_r: Rect2 = art.depot_rect() if next == "store" else art.recruit_rect()
		stage.pivot_offset = target_r.get_center()
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_transition_tween.tween_property(stage, "scale", Vector2(1.11, 1.11), 0.13)
		_transition_tween.parallel().tween_method(_set_shoji_progress, 0.0, 0.5, 0.13)
		_transition_tween.tween_callback(func():
			stage.scale = Vector2.ONE
			stage.pivot_offset = Vector2.ZERO
			_apply_room_state(next, prev, false))
		# 2. Warm shoji screen sliding open revealing the full-bleed interior (~0.20s)
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_transition_tween.tween_method(_set_shoji_progress, 0.5, 1.0, 0.20)
		_transition_tween.tween_callback(_finish_room_transition)
	elif kind == "interior_to_courtyard":
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_transition_tween.tween_method(_set_shoji_progress, 0.0, 0.5, 0.10)
		_transition_tween.tween_callback(func():
			_apply_room_state("", prev, false)
			stage.pivot_offset = size * 0.5
			stage.scale = Vector2(1.05, 1.05))
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_transition_tween.tween_method(_set_shoji_progress, 0.5, 1.0, 0.18)
		_transition_tween.parallel().tween_property(stage, "scale", Vector2.ONE, 0.18)
		_transition_tween.tween_callback(_finish_room_transition)
	else:
		# Crisp directional horizontal shoji slide between rooms
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_transition_tween.tween_method(_set_shoji_progress, 0.0, 0.5, 0.10)
		_transition_tween.tween_callback(func(): _apply_room_state(next, prev, false))
		_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_transition_tween.tween_method(_set_shoji_progress, 0.5, 1.0, 0.16)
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
	if not is_instance_valid(transition_veil) or not transition_veil.visible or size.x < 40.0:
		return
	var p := _shoji_progress # 0 -> 0.5 closing, 0.5 -> 1.0 opening
	var cover := p * 2.0 if p <= 0.5 else (1.0 - p) * 2.0
	var veil := transition_veil
	if _shoji_mode == "room_slide_left" or _shoji_mode == "room_slide_right":
		# Horizontal sliding shoji screen panel sweeping cleanly in the room-switch direction
		var dir := float(_shoji_direction)
		var x_pos: float
		if p <= 0.5:
			x_pos = lerpf(size.x * dir, 0.0, p * 2.0)
		else:
			x_pos = lerpf(0.0, -size.x * dir, (p - 0.5) * 2.0)
		_draw_shoji_panel(veil, Rect2(x_pos, 0.0, size.x, size.y), 0.96)
	else:
		# Twin sliding Japanese shoji doors meeting in the middle & opening gracefully
		var half := size.x * 0.5 * clampf(cover, 0.0, 1.0)
		if half > 2.0:
			_draw_shoji_panel(veil, Rect2(0.0, 0.0, half, size.y), 0.96)
			_draw_shoji_panel(veil, Rect2(size.x - half, 0.0, half, size.y), 0.96)


func _draw_shoji_panel(canvas: Control, r: Rect2, alpha: float) -> void:
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return
	# Warm wooden shoji frame + handmade washi lattice (zero harsh black outlines)
	canvas.draw_rect(r, Color(0.28, 0.19, 0.13, alpha))
	var inner := r.grow(-8.0)
	if inner.size.x > 4.0 and inner.size.y > 4.0:
		canvas.draw_rect(inner, Color(0.95, 0.91, 0.81, alpha * 0.95))
		var gx := inner.position.x + 56.0
		while gx < inner.end.x - 16.0:
			canvas.draw_rect(Rect2(gx, inner.position.y, 3.0, inner.size.y), Color(0.45, 0.32, 0.21, alpha * 0.72))
			gx += 56.0
		var gy := inner.position.y + 56.0
		while gy < inner.end.y - 16.0:
			canvas.draw_rect(Rect2(inner.position.x, gy, inner.size.x, 3.0), Color(0.45, 0.32, 0.21, alpha * 0.72))
			gy += 56.0


func _apply_room_state(next: String, prev: String, animate_main_hall: bool) -> void:
	active_drawer = next
	var in_room := not active_drawer.is_empty()
	var in_main := active_drawer == "expansion"
	var in_store := active_drawer == "store"
	var in_tea := active_drawer == "visitors"
	var in_neighbors := active_drawer == "neighbors"
	var full_interior := in_store or in_tea or in_neighbors

	# Reset stale hover/cursor states across all rooms on switch
	if art != null:
		art.hovered_zone = ""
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
		if in_neighbors and not _full_snapshot.is_empty():
			neighbors_panel.present(_full_snapshot)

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

	var target_shift := -MAIN_HALL_DRAWER_W * 0.50 if in_main else 0.0
	if _shift_tween != null:
		_shift_tween.kill()
		_shift_tween = null
	if animate_main_hall and motion_enabled and is_visible_in_tree():
		_shift_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_shift_tween.tween_property(art, "center_shift_x", target_shift, 0.22)
		_shift_tween.parallel().tween_method(func(_v): _layout_stage_objects(), 0.0, 1.0, 0.22)
		if in_main:
			var final_left := -MAIN_HALL_DRAWER_W - 12.0
			drawer.offset_left = final_left + 44.0
			drawer.offset_right = -12.0 + 44.0
			drawer.modulate.a = 0.0
			_shift_tween.parallel().tween_property(drawer, "offset_left", final_left, 0.20)
			_shift_tween.parallel().tween_property(drawer, "offset_right", -12.0, 0.20)
			_shift_tween.parallel().tween_property(drawer, "modulate:a", 1.0, 0.18)
	else:
		drawer.modulate.a = 1.0
		art.center_shift_x = target_shift
		_layout_stage_objects()

	if in_store:
		_layout_storehouse_overlays.call_deferred()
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
	var full_interior := active_drawer in ["store", "visitors", "neighbors"]
	if backdrop != null:
		backdrop.visible = not full_interior
		backdrop.set_motion_enabled(motion_enabled and not full_interior)
	if window_close_btn != null:
		window_close_btn.visible = not in_room


func _sync_room_switcher() -> void:
	const ROOM_TIPS := {"store": "前往土藏库房", "expansion": "前往本阵主殿", "visitors": "前往招贤茶寮", "neighbors": "前往邻里茶话"}
	for key in room_switch_buttons:
		var k := String(key)
		var btn: Button = room_switch_buttons[key]
		var active: bool = active_drawer == k
		btn.set_pressed_no_signal(active)
		btn.tooltip_text = "再次点击返回庭院" if active else String(ROOM_TIPS.get(k, ""))
		_style_wood_plaque_button(btn, active)
	if _switcher_expand_dot != null:
		_switcher_expand_dot.visible = _can_expand and active_drawer != "expansion"
	if _switcher_mithril_dot != null:
		_switcher_mithril_dot.visible = _mithril_full and active_drawer != "store"


func _sync_dock_buttons() -> void:
	var pairs := [
		[expand_tab, "expansion", "主殿"],
		[visitors_tab, "visitors", "招贤"],
		[store_tab, "store", "库房"],
	]
	if neighbors_tab != null:
		pairs.append([neighbors_tab, "neighbors", "邻里"])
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


func _apply_courtyard_text_theme() -> void:
	overview.get_node("Eyebrow").add_theme_color_override("font_color", SKY_GOLD)
	overview.get_node("Eyebrow").add_theme_color_override("font_shadow_color", SKY_SHADOW)
	overview.get_node("Eyebrow").add_theme_constant_override("shadow_offset_y", 1)
	for label in [overview.get_node("Identity/CampTitle"), level_badge.number]:
		label.add_theme_color_override("font_color", SKY_IVORY)
		label.add_theme_color_override("font_shadow_color", SKY_SHADOW)
		label.add_theme_constant_override("shadow_offset_y", 1)
		label.add_theme_constant_override("shadow_outline_size", 2)
	overview.get_node("Boundary").add_theme_color_override("font_color", SKY_SAND)
	overview.get_node("Boundary").add_theme_color_override("font_shadow_color", SKY_SHADOW)
	overview.get_node("Boundary").add_theme_constant_override("shadow_offset_y", 1)
	# Warm ivory lettering carved onto the dark-cedar wooden veranda (縁側)
	for label in [overview.get_node("Income/Gold/Amount"), overview.get_node("Income/Wood/Amount")]:
		label.add_theme_color_override("font_color", Color("fae7b4"))
		label.add_theme_color_override("font_shadow_color", SKY_SHADOW)
		label.add_theme_constant_override("shadow_offset_y", 1)
	for label in [overview.get_node("CampIncome"), overview.get_node("CampTimer")]:
		label.add_theme_color_override("font_color", WOOD_WARM)
		label.add_theme_color_override("font_shadow_color", SKY_SHADOW)
		label.add_theme_constant_override("shadow_offset_y", 1)
	for key in ["Gold", "Wood"]:
		overview.get_node("Income/" + key + "/Caption").add_theme_color_override("default_color", WOOD_WARM)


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
		plaque.text = "招贤茶寮"
		plaque.position = Vector2((v_btn.size.x - 78.0) * 0.5, v_btn.size.y - 30.0)
		plaque.size = Vector2(78.0, 22.0)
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
	_visitor_count = rows.size()
	visitors_tab.visible = true
	if swap != null:
		swap.visible = active_drawer == "visitors" and _visitor_count > 0
	_sync_dock_buttons()
	var visuals := PackedStringArray()
	for entry in rows:
		var visual := str(entry.get("hero", {}).get("visual_id", ""))
		if not visual.is_empty():
			visuals.append(visual)
		if visuals.size() >= 3:
			break
	var sig := ",".join(visuals)
	if sig == visitor_stage_signature:
		_layout_stage_objects()
		return
	visitor_stage_signature = sig
	for child in courtyard_visitors.get_children():
		courtyard_visitors.remove_child(child)
		child.queue_free()
	if character_library == null:
		_layout_stage_objects()
		return
	for visual_id in visuals:
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.draw.connect(func():
			var cx := floorf(holder.size.x * 0.5 / 2.0) * 2.0
			var by := floorf((holder.size.y - 6.0) / 2.0) * 2.0
			holder.draw_rect(Rect2(cx - 14.0, by, 28.0, 4.0), Color(0.06, 0.04, 0.03, 0.36)))
		var sprite := PixelActor.new()
		sprite.ground_ratio = 0.94
		sprite.preserve_relative_size = true
		sprite.focus_idle_camera = true
		sprite.keep_idle_scale = true
		sprite.max_display_size = Vector2(58.0, 64.0)
		sprite.scale_step = 0.5
		sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.add_child(sprite)
		courtyard_visitors.add_child(holder)
		sprite.set_visual(character_library, visual_id)
		sprite.set_motion_enabled(motion_enabled)
		sprite.actor.flip_h = true
	_layout_stage_objects()


func present(snapshot: Dictionary) -> void:
	_full_snapshot = snapshot
	var camp: Dictionary = snapshot.camp
	var level := int(camp.level)
	var ceiling := int(snapshot.get("camp_cap", level))
	var capped := bool(snapshot.get("camp_at_cap", false))
	var completed := bool(snapshot.get("camp_at_maximum", false))
	_can_expand = not capped and bool(camp.get("action", {}).get("ok", false))
	_mithril_full = int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 3)))
	art.set_level(level)
	level_badge.set_level(level)
	next_badge.set_level(level, "→ %d" % (level + 1))
	# Ultra-restrained Courtyard top-left identity: ONE serene line "草创营舍  LV 1" (region cap & progress on hover!)
	overview.get_node("Eyebrow").text = art.stage_name()
	overview.get_node("Eyebrow").visible = false
	overview.get_node("Identity/CampTitle").text = art.stage_name()
	overview.get_node("Boundary").visible = false

	var gold_hr := roundi(float(camp.gold_per_tick) * 3600.0 / float(camp.period))
	var wood_hr := roundi(float(camp.wood_per_tick) * 3600.0 / float(camp.period))
	var next_gold_hr := roundi(float(camp.get("next_gold_per_tick", camp.gold_per_tick)) * 3600.0 / float(camp.period))
	var next_wood_hr := roundi(float(camp.get("next_wood_per_tick", camp.wood_per_tick)) * 3600.0 / float(camp.period))

	# Zero-duplication Main Hall roller header: Lv appears ONCE, yield increase shown inline!
	drawer_title.text = "Lv.%d" % level if capped else "Lv.%d → %d" % [level, level + 1]
	if main_hall_tier_label != null:
		main_hall_tier_label.text = art.stage_name()
	if main_hall_header_sub != null:
		var g_str := "+%d→%d" % [gold_hr, next_gold_hr] if (not capped and next_gold_hr > gold_hr) else "+%d" % gold_hr
		var w_str := "+%d→%d" % [wood_hr, next_wood_hr] if (not capped and next_wood_hr > wood_hr) else "+%d" % wood_hr
		main_hall_header_sub.text = "金币 %s/时  ·  木材 %s/时" % [g_str, w_str]

	var frontier: Dictionary = snapshot.get("camp_frontier", {})
	var region_name := str(frontier.get("name", ""))
	var region_progress := int(frontier.get("progress", snapshot.get("progress", 0)))
	var progress_text := "进度 %d/%d · 追随者 %d/%d" % [region_progress, snapshot.get("progress_full", 0), snapshot.get("followers", 0), snapshot.get("duel_followers", 0)]
	var boundary: Label = overview.get_node("Boundary")
	boundary.text = "%s · 上限 %d" % [region_name, ceiling] if not region_name.is_empty() else "上限 Lv.%d" % ceiling
	var gate_hint := "通关区域决斗可提高本阵扩建上限。" if bool(frontier.get("can_raise_cap", true)) else "当前内容最高可扩建至 %d 级。" % ceiling
	boundary.tooltip_text = (region_name + " · " if not region_name.is_empty() else "") + progress_text + "\n" + gate_hint
	overview.get_node("Identity").tooltip_text = boundary.tooltip_text
	overview.get_node("Income/Gold/Amount").text = "+%d" % gold_hr
	overview.get_node("Income/Wood/Amount").text = "+%d" % wood_hr
	var timing := "每 %d 秒自动入库：金币 +%d · 木材 +%d。关闭管理窗口仍持续产出。" % [camp.period, camp.gold_per_tick, camp.wood_per_tick]
	overview.get_node("CampIncome").tooltip_text = timing
	overview.get_node("CampTimer").tooltip_text = timing
	if veranda_water_clock != null:
		veranda_water_clock.tooltip_text = timing

	expansion.get_node("NextLevel").text = "营建已全部完成" if completed else "本境已筑成" if capped else "Lv.%d → %d" % [level, level + 1]
	expansion.get_node("NextLevel").visible = capped
	expansion.get_node("LevelTransition").visible = false
	expansion.get_node("CostHeading").visible = not capped
	_present_costs(snapshot, capped)
	var benefit: Label = expansion.get_node("Benefit")
	benefit.text = "当前修习上限 %d 级" % snapshot.level_cap if completed else "通关本境决斗，开放下一段扩建" if capped else " · ".join(_upgrade_benefits(snapshot))
	if capped and not completed and not region_name.is_empty():
		benefit.text = "通关「%s」决斗后继续 · 进度 %d/%d" % [region_name, region_progress, snapshot.get("progress_full", 0)]
	# Hide Benefit when normal because scale deltas now render IN-PLACE inside the 4 tiles (zero duplication!)
	benefit.visible = capped
	benefit.tooltip_text = ("当前每轮：金币 +%d · 木材 +%d" % [camp.gold_per_tick, camp.wood_per_tick] if completed else "扩建后每轮：金币 +%d · 木材 +%d" % [camp.get("next_gold_per_tick", camp.gold_per_tick), camp.get("next_wood_per_tick", camp.wood_per_tick)]) + "\n" + boundary.tooltip_text

	var upgrade_btn: Button = expansion.get_node("CampUpgrade")
	var expedition_btn: Button = expansion.get_node("Expedition")
	upgrade_btn.text = "本境扩建已满" if capped else "扩建"
	upgrade_btn.visible = not capped
	expedition_btn.visible = capped
	expedition_btn.text = "查看远征" if completed else "前往远征"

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
	if neighbors_panel != null:
		neighbors_panel.present(snapshot)

	_sync_dock_buttons()
	_sync_preview_pills()
	_update_courtyard_tooltips(snapshot)
	_last_snapshot = {"camp": {"level": level}, "run_seed": snapshot.get("run_seed", 0)}
	for key in ["level_cap", "party_limit", "roster_limit", "job_limit"]:
		_last_snapshot[key] = snapshot.get(key, 0)
	_arrange()


func _upgrade_benefits(snapshot: Dictionary) -> PackedStringArray:
	var camp: Dictionary = snapshot.camp
	var parts := PackedStringArray()
	if int(camp.get("next_level_cap", snapshot.level_cap)) > int(snapshot.level_cap):
		parts.append("修习上限 %d→%d" % [snapshot.level_cap, camp.next_level_cap])
	for entry in [["每队出征上限", "party_limit", Data.party_cap(int(camp.level) + 1)], ["旅团名额", "roster_limit", Data.roster_cap(int(camp.level) + 1)], ["职业种类", "job_limit", Data.job_cap(int(camp.level) + 1)]]:
		if int(entry[2]) > int(snapshot.get(entry[1], entry[2])):
			parts.append("%s %d→%d" % [entry[0], snapshot[entry[1]], entry[2]])
	for entry in [["金币", "gold_per_tick", "next_gold_per_tick"], ["木材", "wood_per_tick", "next_wood_per_tick"]]:
		var current := int(camp.get(entry[1], 0))
		var after := int(camp.get(entry[2], current))
		if after > current:
			parts.append("%s时产 %d→%d" % [entry[0], roundi(current * 3600.0 / float(camp.period)), roundi(after * 3600.0 / float(camp.period))])
	return parts


func _present_costs(snapshot: Dictionary, capped: bool) -> void:
	var camp: Dictionary = snapshot.camp
	var costs: HFlowContainer = expansion.get_node("Costs")
	costs.visible = not capped
	var signature := JSON.stringify([camp.upgrade, snapshot.get("gold", 0), snapshot.get("wood", 0), snapshot.get("iron", 0)])
	if signature != cost_signature:
		cost_signature = signature
		for key in ["gold", "wood", "iron"]:
			var amount := int(camp.upgrade.get(key, 0))
			var stock := int(snapshot.get(key, 0))
			var chip: HBoxContainer = costs.get_node_or_null(key)
			if chip == null:
				chip = _resource("coin" if key == "gold" else key, "", "", true)
				chip.name = key
				chip.mouse_filter = Control.MOUSE_FILTER_STOP
				chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				for ch in chip.get_children():
					if ch is Control:
						ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var target_key := String(key)
				chip.set_meta("hovered", false)
				chip.mouse_entered.connect(func():
					chip.set_meta("hovered", true)
					chip.queue_redraw())
				chip.mouse_exited.connect(func():
					chip.set_meta("hovered", false)
					chip.queue_redraw())
				chip.draw.connect(func():
					if bool(chip.get_meta("hovered", false)):
						var cr := Rect2(Vector2(-4.0, -2.0), chip.size + Vector2(8.0, 4.0))
						chip.draw_rect(cr, Color(0.84, 0.74, 0.56, 0.42)))
				chip.gui_input.connect(func(event: InputEvent):
					if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
						_jump_to_storehouse_bay(target_key))
				_focusable(chip, ESTATE_GOLD)
				costs.add_child(chip)
			var label: Label = chip.get_child(1)
			# Single-line inline "持有 / 所需" eliminates the duplicate "还差" second row!
			label.text = "%s/%s" % [ResourceText.compact_amount(stock), ResourceText.compact_amount(amount)]
			label.add_theme_color_override("font_color", ESTATE_IVORY if stock >= amount else ESTATE_ALERT)
			var gap := maxi(0, amount - stock)
			var tip := "%s：现有 %s / 所需 %s" % [ResourceText.NAMES[key], _number(stock), _number(amount)]
			if gap > 0:
				tip += "（还差 %s）" % _number(gap)
			tip += "\n点击直达库房聚焦对应货架"
			chip.tooltip_text = tip
	var reason: RichTextLabel = expansion.get_node("CampReason")
	var action: Dictionary = camp.action
	var missing := {}
	for key in ["gold", "wood", "iron"]:
		var gap := int(camp.upgrade.get(key, 0)) - int(snapshot.get(key, 0))
		if gap > 0:
			missing[key] = _number(gap)
	if not capped and not missing.is_empty():
		reason.set_amounts(missing, "还差 ")
	else:
		reason.set_description(str(action.get("reason", "")))
	reason.tooltip_text = str(action.get("reason", ""))
	# Costs already show "持有/所需" inline in vermilion when short; only surface CampReason for non-material locks!
	reason.visible = not capped and not bool(action.get("ok", false)) and missing.is_empty()


func _present_capacity(snapshot: Dictionary, capped := false) -> void:
	var camp_lvl := int(snapshot.camp.level)
	var next_cap := int(snapshot.camp.get("next_level_cap", snapshot.level_cap))
	var next_party := Data.party_cap(camp_lvl + 1)
	var next_roster := Data.roster_cap(camp_lvl + 1)
	var next_job := Data.job_cap(camp_lvl + 1)
	var rising := {
		"Training": not capped and next_cap > int(snapshot.level_cap),
		"Party": not capped and next_party > int(snapshot.party_limit),
		"Roster": not capped and next_roster > int(snapshot.roster_limit),
		"Jobs": not capped and next_job > int(snapshot.job_limit),
	}
	var capacity := {
		"Training": "%d→%d" % [snapshot.level_cap, next_cap] if rising.Training else "%d" % snapshot.level_cap,
		"Party": "%d/%d→%d" % [snapshot.party.size(), snapshot.party_limit, next_party] if rising.Party else "%d/%d" % [snapshot.party.size(), snapshot.party_limit],
		"Roster": "%d/%d→%d" % [snapshot.roster_count, snapshot.roster_limit, next_roster] if rising.Roster else "%d/%d" % [snapshot.roster_count, snapshot.roster_limit],
		"Jobs": "%d/%d→%d" % [snapshot.get("job_count", 0), snapshot.job_limit, next_job] if rising.Jobs else "%d/%d" % [snapshot.get("job_count", 0), snapshot.job_limit],
	}
	training_badge.set_level(int(snapshot.level_cap), "→%d" % next_cap if rising.Training else "")
	for key in capacity:
		capacity_grid.get_node(key + "/Body/Value").text = capacity[key]
	capacity_grid.get_node("Training/Body/Value").add_theme_color_override("font_color", ESTATE_GOLD if rising.Training else ESTATE_IVORY)
	var limits := {
		"Party": [snapshot.party.size(), snapshot.party_limit, "party_next_camp"],
		"Roster": [snapshot.roster_count, snapshot.roster_limit, "roster_next_camp"],
		"Jobs": [snapshot.get("job_count", 0), snapshot.job_limit, "job_next_camp"],
	}
	for key in limits:
		var entry: Array = limits[key]
		var full := int(entry[0]) >= int(entry[1])
		var tile: Control = capacity_grid.get_node(key)
		var caption: RichTextLabel = tile.get_node("Body/Caption")
		var title: String = {"Party": "席位", "Roster": "名额", "Jobs": "职业"}[key]
		caption.set_description(title)
		var val_col: Color = ESTATE_GOLD if bool(rising[key]) else (ESTATE_ALERT if full else ESTATE_IVORY)
		tile.get_node("Body/Value").add_theme_color_override("font_color", val_col)
		tile.tooltip_text = title + (" · 已满\n" if full else "\n") + _next(int(snapshot.get(entry[2], -1)))
		if key == "Party":
			tile.tooltip_text += "\n一队、二队各自使用此上限 · 编队费用 %d / %d · 在居所或远征调整编队" % [snapshot.get("party_cost", 0), snapshot.get("party_budget", 0)]
		elif key == "Roster":
			var v_cnt: int = snapshot.get("lobby", []).size() if snapshot.has("lobby") else _visitor_count
			_roster_can_recruit = (not full) and v_cnt > 0
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _roster_can_recruit else Control.CURSOR_ARROW
			if _roster_can_recruit:
				tile.tooltip_text += "\n点击前往招贤茶寮招募新成员"
	capacity_grid.get_node("Training/Body/Caption").set_description("修习")
	capacity_grid.get_node("Training").tooltip_text = "当前修习上限 %d 级 · 扩建本阵提高上限" % snapshot.level_cap

func _present_visitors_status(snapshot: Dictionary) -> void:
	var count := int(snapshot.get("roster_count", 0))
	var limit := int(snapshot.get("roster_limit", 4))
	var full := count >= limit
	_roster_full = full
	var next_level := int(snapshot.get("roster_next_camp", -1))
	if roster_cap_label != null:
		roster_cap_label.text = "%d/%d" % [count, limit]
		roster_cap_label.add_theme_color_override("font_color", Color("f4b094") if full else WOOD_IVORY)
	if roster_cap_arrow != null:
		roster_cap_arrow.visible = full
	if roster_cap_plaque != null:
		roster_cap_plaque.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if full else Control.CURSOR_ARROW
		var tip := "旅团名额 %d/%d" % [count, limit]
		if full:
			tip += "\n已满 · 点击前往主殿扩建（" + ("本阵 %d 级增加名额" % next_level if next_level > 0 else "已开放全部名额") + "）"
		else:
			tip += "\n尚有 %d 个空位可招贤" % (limit - count)
		roster_cap_plaque.tooltip_text = tip
	# Keep hidden backing label synced cleanly for any tooling/inspection
	var parts := PackedStringArray()
	if full:
		parts.append("旅团已满 %d/%d" % [count, limit])
		parts.append("本阵 %d 级增加名额" % next_level if next_level > 0 else "已开放全部名额")
	visitor_status.text = " · ".join(parts)
	visitor_status.tooltip_text = roster_cap_plaque.tooltip_text if roster_cap_plaque != null else visitor_status.text


func _present_result(snapshot: Dictionary) -> void:
	if _last_snapshot.is_empty():
		return
	var previous := int(_last_snapshot.camp.level)
	var level := int(snapshot.camp.level)
	if level < previous or snapshot.get("run_seed", 0) != _last_snapshot.get("run_seed", 0):
		result_label.hide()
		result_timer.stop()
		return
	if level <= previous:
		return
	if level != previous + 1 or not is_visible_in_tree():
		result_label.hide()
		return
	var parts := PackedStringArray(["本阵升至 %d 级" % level])
	for entry in [["level_cap", "修习上限"], ["party_limit", "每队出征上限"], ["roster_limit", "旅团名额"], ["job_limit", "职业容量"]]:
		var delta := int(snapshot.get(entry[0], 0)) - int(_last_snapshot.get(entry[0], 0))
		if delta > 0:
			parts.append("%s +%d" % [entry[1], delta])
	result_label.tooltip_text = " · ".join(parts)
	result_label.text = result_label.tooltip_text
	result_label.show()
	if result_toast != null:
		result_toast.show()
	result_timer.start()
	sound_requested.emit("wood")
	# Auto-exit blueprint view on expansion so the player immediately sees the live carpentry celebration on the real hall!
	if art != null and bool(art.blueprint_active):
		art.blueprint_active = false
		art.set_preview_level(0)
		_sync_preview_pills()
	art.trigger_upgrade_celebration()
	_layout_stage_objects.call_deferred()
	if motion_enabled and is_visible_in_tree():
		_scroll_stamp_alpha = 1.0
		if is_instance_valid(_scroll_stamp_overlay):
			_scroll_stamp_overlay.queue_redraw()
			var st_tw := create_tween()
			st_tw.tween_method(func(v: float):
				_scroll_stamp_alpha = v
				if is_instance_valid(_scroll_stamp_overlay):
					_scroll_stamp_overlay.queue_redraw(), 1.0, 0.0, 1.45).set_delay(0.45)
		for entry in [["Training", "level_cap"], ["Party", "party_limit"], ["Roster", "roster_limit"], ["Jobs", "job_limit"]]:
			if int(snapshot.get(entry[1], 0)) <= int(_last_snapshot.get(entry[1], 0)):
				continue
			var tile: Control = capacity_grid.get_node(entry[0])
			tile.self_modulate = Color("ffe4a8")
			var tween := create_tween()
			tween.tween_property(tile, "self_modulate", Color.WHITE, 0.45)
			_capacity_tweens.append(tween)
	_capacity_tweens = _capacity_tweens.filter(func(tween): return tween.is_running())


func update_progress(progress: Dictionary) -> void:
	var frac := float(progress.get("fraction", 0))
	if _veranda_frac > 0.75 and frac < 0.25 and motion_enabled:
		_veranda_splash = 1.0
	_veranda_frac = clampf(frac, 0.0, 1.0)
	_veranda_splash = maxf(0.0, _veranda_splash - 0.08)
	_veranda_elapsed += 0.08
	overview.get_node("CampProgress").value = frac * 100.0
	var seconds := ceili(maxf(0.0, float(progress.get("remaining", 0))))
	overview.get_node("CampTimer").text = "%d 秒" % seconds if seconds > 0 else "入库"
	if is_instance_valid(veranda_water_clock):
		veranda_water_clock.queue_redraw()
	if storehouse_stage != null:
		storehouse_stage.update_progress(frac)


func _next(level: int) -> String:
	return "本阵 %d 级开放下一档" % level if level > 0 else "已开放全部名额"


func present_materials(snapshot: Dictionary) -> void:
	if storehouse_stage != null:
		storehouse_stage.present(snapshot)

	# 1. Update matching Gold Coffer wooden tally plaque
	var camp: Dictionary = snapshot.get("camp", {})
	var gold_stock := int(snapshot.get("gold", 0))
	var gold_tick := int(camp.get("gold_per_tick", 0))
	var period := maxi(1, int(camp.get("period", 30)))
	if gold_plaque != null:
		gold_plaque.get_node("Body/Heading/Amount").text = ResourceText.compact_amount(gold_stock)
		var g_rate: Label = gold_plaque.get_node("Body/Rate")
		g_rate.text = "+%d / %d 秒" % [gold_tick, period]
		gold_plaque.tooltip_text = "金币 · 持有 %s\n每 %d 秒自动入库 +%d\n离线累积最多 8 小时" % [_number(gold_stock), period, gold_tick]
		if storehouse_stage != null:
			storehouse_stage.set_bay_tooltip("gold", gold_plaque.tooltip_text)
		_style_bay_plaque(gold_plaque, false)

	# 2. Update the 7 material bay wooden tally plaques inside `materials` (all 6 Data.MATERIALS + metal)
	var by_id := {}
	for row in snapshot.get("material_rows", []):
		by_id[str(row.id)] = row
	var entries: Array = []
	for spec in Data.MATERIALS:
		var mid := String(spec.id)
		if by_id.has(mid):
			entries.append(by_id[mid].duplicate(true))
		else:
			entries.append({
				"id": mid,
				"name": String(spec.name),
				"amount": int(snapshot.get(mid, 0)),
				"income": 0,
				"period": Data.CAMP_PERIOD * float(Data.MATERIAL_EVERY_N_CAMP_TICKS),
				"note": String(spec.get("note", "招募对应类别的成员后开启产出")),
			})
	entries.append({"id": "metal", "name": "秘银", "amount": snapshot.get("metals", 0), "income": 0, "period": 43200, "remaining": ceili(float(snapshot.get("metal_remaining", 0)) / 60.0), "cap": snapshot.get("metal_cap", 3)})
	var signature := JSON.stringify(entries)
	if signature == material_signature:
		return
	material_signature = signature
	var ids := PackedStringArray()
	for entry in entries:
		var id := str(entry.id)
		ids.append(id)
		var tile: PanelContainer = materials.get_node_or_null(id)
		if tile == null:
			tile = _create_bay_plaque(id, str(entry.name))
			materials.add_child(tile)
		materials.move_child(tile, ids.size() - 1)
		var amount_val := int(entry.amount)
		var income_val := int(entry.income)
		var inactive := id != "metal" and id != "wood" and income_val <= 0 and amount_val <= 0
		var amount: Label = tile.get_node("Body/Heading/Amount")
		amount.text = ResourceText.compact_amount(amount_val) + " / %d" % int(entry.cap) if id == "metal" else ResourceText.compact_amount(amount_val)
		var rate: Label = tile.get_node("Body/Rate")
		if id == "metal":
			rate.text = "已凝满" if amount_val >= int(entry.cap) else "%.1f 小时后" % (float(entry.remaining) / 60.0) if int(entry.remaining) >= 60 else "%d 分钟后" % int(entry.remaining)
		else:
			rate.text = "+%d / %d 秒" % [income_val, int(entry.period)] if income_val > 0 else "—"
			rate.tooltip_text = "招募对应类别的成员后开启产出，已有库存仍可使用。" if income_val <= 0 else rate.text
			rate.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_bay_plaque(tile, inactive)
		if id == "metal" and amount_val >= int(entry.cap):
			rate.add_theme_color_override("font_color", Color("9fd8f5"))
		var note := "星台每 12 小时凝结 1 枚，最多 %d 枚" % int(snapshot.get("metal_cap", 3)) if id == "metal" else str(entry.get("note", ""))
		tile.tooltip_text = "%s · 持有 %s\n%s\n%s" % [entry.name, _number(amount_val), rate.text, note]
		if inactive:
			tile.tooltip_text += "\n点击前往招贤茶寮招募对应武者 →"
		if storehouse_stage != null:
			storehouse_stage.set_bay_tooltip(id, tile.tooltip_text)
	for tile in materials.get_children():
		if not ids.has(str(tile.name)):
			materials.remove_child(tile)
			tile.queue_free()
	if storehouse_stage != null:
		_sync_storehouse_bay_hover(storehouse_stage.focused_id)
	_mithril_full = int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 3)))
	_sync_dock_buttons()
	_update_courtyard_tooltips(snapshot)
	_layout_storehouse_overlays.call_deferred()


func _update_courtyard_tooltips(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	var camp: Dictionary = snapshot.get("camp", {})
	var lvl := int(camp.get("level", 1))
	var capped := bool(snapshot.get("camp_at_cap", false))
	var completed := bool(snapshot.get("camp_at_maximum", false))
	var gold_stock := int(snapshot.get("gold", 0))
	var metals := int(snapshot.get("metals", 0))
	var m_cap := maxi(1, int(snapshot.get("metal_cap", 3)))
	var r_cnt := int(snapshot.get("roster_count", 0))
	var r_lim := int(snapshot.get("roster_limit", 4))
	var v_cnt: int = snapshot.get("lobby", []).size() if snapshot.has("lobby") else _visitor_count

	if _hotspot_buttons.has("expansion"):
		var h_tip: String
		if completed:
			h_tip = "本阵主殿 · Lv.%d · 营建已全部完成" % lvl
		elif capped:
			h_tip = "本阵主殿 · Lv.%d · 本境已筑成" % lvl
		elif _can_expand:
			h_tip = "本阵主殿 · Lv.%d → %d 可扩建" % [lvl, lvl + 1]
		else:
			h_tip = "本阵主殿 · Lv.%d · 资材未齐" % lvl
		_hotspot_buttons["expansion"].tooltip_text = h_tip
	if _hotspot_buttons.has("store"):
		var m_txt := "秘银已凝满" if metals >= m_cap else "秘银 %d/%d" % [metals, m_cap]
		_hotspot_buttons["store"].tooltip_text = "土藏库房 · %s · 金币 %s" % [m_txt, ResourceText.compact_amount(gold_stock)]
	if _hotspot_buttons.has("visitors"):
		var v_txt := "群贤皆已归帐" if v_cnt <= 0 else ("旅团已满 %d/%d" % [r_cnt, r_lim] if r_cnt >= r_lim else "%d 位待招 · 旅团 %d/%d" % [v_cnt, r_cnt, r_lim])
		_hotspot_buttons["visitors"].tooltip_text = "招贤茶寮 · %s" % v_txt


func _sync_storehouse_bay_hover(focused: String) -> void:
	if gold_plaque != null:
		var g_hov := focused == "gold"
		gold_plaque.set_meta("hovered", g_hov)
		gold_plaque.add_theme_stylebox_override("panel", UI.padded_ornament("573e2af6" if g_hov else "463121f2", "b08354" if g_hov else "966e46", 9.0, 4.0, "panel", false, "wood_plaque"))
		gold_plaque.queue_redraw()
	if materials == null:
		return
	for tile in materials.get_children():
		if not (tile is PanelContainer):
			continue
		var is_hov: bool = String(tile.name) == focused
		tile.set_meta("hovered", is_hov)
		if bool(tile.get_meta("dim_inactive", false)):
			var rate: Label = tile.get_node_or_null("Body/Rate")
			if rate != null:
				rate.text = "去招贤 ›" if is_hov else "—"
				rate.add_theme_color_override("font_color", Color("f2ca7e") if is_hov else Color("8a7c68"))
			if is_hov:
				tile.add_theme_stylebox_override("panel", UI.padded_ornament("3f2d1ee8", "8c6645", 9.0, 4.0, "panel", false, "wood_plaque"))
				tile.get_node("Body/Heading/Name").add_theme_color_override("font_color", Color("e6d4b3"))
			else:
				tile.add_theme_stylebox_override("panel", UI.padded_ornament("2b2017b0", "523c2a", 9.0, 4.0, "panel", false, "wood_plaque"))
				tile.get_node("Body/Heading/Name").add_theme_color_override("font_color", Color("a89882"))
		else:
			tile.add_theme_stylebox_override("panel", UI.padded_ornament("573e2af6" if is_hov else "463121f2", "b08354" if is_hov else "966e46", 9.0, 4.0, "panel", false, "wood_plaque"))
		tile.queue_redraw()


func _create_bay_plaque(id: String, title: String) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = id
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_focusable(tile, Color("f0c869"))
	tile.mouse_entered.connect(func():
		if storehouse_stage != null:
			storehouse_stage.set_focused_resource(id))
	tile.focus_entered.connect(func():
		if storehouse_stage != null:
			storehouse_stage.set_focused_resource(id))
	tile.mouse_exited.connect(func():
		if storehouse_stage != null and storehouse_stage.focused_id == id:
			storehouse_stage.set_focused_resource(""))
	tile.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_on_shelf_selected(id))

	var body := VBoxContainer.new()
	body.name = "Body"
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 2)
	tile.add_child(body)

	# Keep exact Body/Heading/{Icon, Name, Amount} + Body/Rate hierarchy for resource contracts!
	var heading := HBoxContainer.new()
	heading.name = "Heading"
	heading.add_theme_constant_override("separation", 6)
	body.add_child(heading)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = UI.icon(UI.resource_symbol(id))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(16, 16)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.name = "Name"
	name_lbl.text = title
	name_lbl.theme_type_variation = "CaptionLabel"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(name_lbl)

	var amount := Label.new()
	amount.name = "Amount"
	amount.theme_type_variation = "SectionLabel"
	amount.add_theme_font_size_override("font_size", 14)
	heading.add_child(amount)

	var rate := Label.new()
	rate.name = "Rate"
	rate.theme_type_variation = "CaptionLabel"
	rate.add_theme_font_size_override("font_size", 11)
	body.add_child(rate)
	_style_bay_plaque(tile, false)
	return tile


func _style_bay_plaque(tile: PanelContainer, dim_inactive: bool) -> void:
	tile.set_meta("dim_inactive", dim_inactive)
	if dim_inactive:
		tile.add_theme_stylebox_override("panel", UI.padded_ornament("2b2017b0", "523c2a", 9.0, 4.0, "panel", false, "wood_plaque"))
		tile.get_node("Body/Heading/Icon").modulate = Color(0.70, 0.65, 0.58, 0.70)
		tile.get_node("Body/Heading/Name").add_theme_color_override("font_color", Color("a89882"))
		tile.get_node("Body/Heading/Amount").add_theme_color_override("font_color", Color("968772"))
		tile.get_node("Body/Rate").add_theme_color_override("font_color", Color("8a7c68"))
	else:
		tile.add_theme_stylebox_override("panel", UI.padded_ornament("463121f2", "966e46", 9.0, 4.0, "panel", false, "wood_plaque"))
		tile.get_node("Body/Heading/Icon").modulate = Color.WHITE
		tile.get_node("Body/Heading/Name").add_theme_color_override("font_color", Color("e6d4b3"))
		tile.get_node("Body/Heading/Amount").add_theme_color_override("font_color", Color("fae7b4"))
		tile.get_node("Body/Rate").add_theme_color_override("font_color", Color("b8cfa2"))
	tile.queue_redraw()


func _refresh_ledger_popover() -> void:
	if ledger_entries_box == null or ledger_summary_label == null:
		return
	for child in ledger_entries_box.get_children():
		ledger_entries_box.remove_child(child)
		child.queue_free()

	var camp: Dictionary = _full_snapshot.get("camp", {})
	var period := maxi(1, int(camp.get("period", 30)))
	var gold_hr := roundi(float(camp.get("gold_per_tick", 0)) * 3600.0 / float(period))
	var wood_hr := roundi(float(camp.get("wood_per_tick", 0)) * 3600.0 / float(period))
	var secs := maxi(0, int(_offline_reward.get("seconds", 0)))
	var items: Array = []
	if secs >= 5:
		if int(_offline_reward.get("gold", 0)) > 0:
			items.append(["coin", "金币", "+%s" % _number(int(_offline_reward.gold))])
		if int(_offline_reward.get("wood", 0)) > 0:
			items.append(["wood", "木材", "+%s" % _number(int(_offline_reward.wood))])
		for raw in _offline_reward.get("materials", []):
			var text := str(raw).strip_edges()
			var parts := text.split("+")
			if parts.size() >= 2:
				var m_name := parts[0].strip_edges()
				var m_key: Variant = ResourceText.NAMES.find_key(m_name)
				items.append([UI.resource_symbol(str(m_key)) if m_key != null else "reward", m_name, "+" + parts[1].strip_edges()])
		if int(_offline_reward.get("metals", 0)) > 0:
			items.append(["metal", "秘银", "+%d" % int(_offline_reward.metals)])
	if secs >= 5 and not items.is_empty():
		var hrs := secs / 3600
		var mins := (secs % 3600) / 60
		var dur := "%d时%d分" % [hrs, mins] if hrs > 0 else "%d分%d秒" % [mins, secs % 60]
		ledger_summary_label.text = "离线 %s · 上限8时" % dur
		for it in items:
			ledger_entries_box.add_child(_ledger_row(it[0], it[1], it[2]))
	else:
		ledger_summary_label.text = "当前入库效率 · 离线最多8时"
		ledger_entries_box.add_child(_ledger_row("coin", "金币时产", "+%s / 时" % _number(gold_hr)))
		ledger_entries_box.add_child(_ledger_row("wood", "木材时产", "+%s / 时" % _number(wood_hr)))
		for row in _full_snapshot.get("material_rows", []):
			if int(row.get("income", 0)) > 0 and str(row.get("id", "")) != "wood":
				ledger_entries_box.add_child(_ledger_row(UI.resource_symbol(str(row.id)), str(row.name), "+%d / %d 秒" % [int(row.income), int(row.period)]))


func _ledger_row(icon_key: String, title: String, value: String) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.add_theme_stylebox_override("panel", UI.padded_ornament("e7dbc3", "966e46", 9.0, 4.0, "panel", false, "bamboo_slot"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	slot.add_child(row)
	var ic := TextureRect.new()
	ic.texture = UI.icon(icon_key)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.custom_minimum_size = Vector2(16, 16)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(ic)
	var name_l := Label.new()
	name_l.text = title
	name_l.theme_type_variation = "CaptionLabel"
	name_l.add_theme_color_override("font_color", ESTATE_SAND)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	var val_l := Label.new()
	val_l.text = value
	val_l.theme_type_variation = "SectionLabel"
	val_l.add_theme_color_override("font_color", ESTATE_IVORY)
	row.add_child(val_l)
	return slot


func _number(value: int) -> String:
	return ResourceText._exact_amount(value)


func _focusable(control: Control, ring_color := Color("d6b87b")) -> void:
	control.focus_mode = Control.FOCUS_ALL
	control.focus_entered.connect(control.queue_redraw)
	control.focus_exited.connect(control.queue_redraw)
	control.draw.connect(func():
		if control.has_focus():
			control.draw_rect(Rect2(Vector2.ZERO, control.size).grow(1), ring_color, false, 1))


func _resource(symbol: String, value: String, caption: String, available: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var icon := TextureRect.new()
	icon.texture = UI.icon(symbol)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(18, 18)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = value
	label.theme_type_variation = "BodyLabel"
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
	if neighbors_panel != null:
		neighbors_panel.set_motion_enabled(enabled)
	if backdrop != null:
		backdrop.set_motion_enabled(enabled and not is_full_interior_open())
	for holder in courtyard_visitors.get_children():
		if holder.get_child_count() > 0 and holder.get_child(0).has_method("set_motion_enabled"):
			holder.get_child(0).set_motion_enabled(enabled)
	preload("res://scripts/views/camp_texture_motion.gd").apply(self, enabled)
	if not enabled:
		if _transition_tween != null:
			_transition_tween.kill()
			_transition_tween = null
		if _recruit_drawer_tween != null:
			_recruit_drawer_tween.kill()
			_recruit_drawer_tween = null
		if _shift_tween != null:
			_shift_tween.kill()
			_shift_tween = null
		transition_active = false
		if transition_veil != null:
			transition_veil.visible = false
		stage.scale = Vector2.ONE
		stage.pivot_offset = Vector2.ZERO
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
	overview.get_node("Eyebrow").offset_left = 22.0
	overview.get_node("Eyebrow").offset_top = 14.0
	overview.get_node("Identity").offset_left = 22.0
	overview.get_node("Identity").offset_top = 18.0
	overview.get_node("Boundary").offset_left = 22.0
	overview.get_node("Boundary").offset_top = 56.0
	overview.get_node("Income").offset_left = 24.0
	overview.get_node("Income").offset_top = -46.0
	overview.get_node("Income").offset_bottom = -16.0
	overview.get_node("CampProgress").offset_left = 24.0
	overview.get_node("CampProgress").offset_top = -18.0
	overview.get_node("CampProgress").offset_bottom = -12.0
	overview.get_node("CampTimer").anchor_left = 1.0
	overview.get_node("CampTimer").anchor_right = 1.0
	overview.get_node("CampTimer").offset_left = -316.0
	overview.get_node("CampTimer").offset_right = -264.0
	overview.get_node("CampTimer").offset_top = -41.0
	overview.get_node("CampTimer").offset_bottom = -21.0
	overview.get_node("CampTimer").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Main Hall right protruding wooden-roller washi scroll (snug 356px height including top/bottom rollers!)
	var avail_h := maxf(240.0, size.y - 64.0) if size.y > 100.0 else 636.0
	var main_h := minf(356.0, avail_h)
	var main_top := floorf(52.0 + (avail_h - main_h) * 0.5)
	drawer.anchor_left = 1.0
	drawer.anchor_right = 1.0
	drawer.anchor_top = 0.0
	drawer.anchor_bottom = 0.0
	drawer.offset_left = -MAIN_HALL_DRAWER_W - 20.0
	drawer.offset_right = -12.0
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
	# Authentic Wide-Plank Weathered Cedar Veranda Deck (广缘实木檐廊) flush along the bottom edge!
	if not is_instance_valid(veranda_dock):
		return
	var c := veranda_dock
	var s := c.size
	if s.x < 40.0 or s.y < 20.0:
		return
	# Top cast shadow onto courtyard gravel + thick veranda front beam
	c.draw_rect(Rect2(0.0, -4.0, s.x, 4.0), Color(0.05, 0.03, 0.01, 0.34))
	c.draw_rect(Rect2(0.0, 0.0, s.x, 6.0), Color("291b11"))
	c.draw_rect(Rect2(0.0, 1.0, s.x, 2.0), Color("6e4d34"))
	# Warm dark cedar deck planks running horizontally with staggered longitudinal board joints
	c.draw_rect(Rect2(0.0, 6.0, s.x, s.y - 6.0), Color("402c1d"))
	c.draw_rect(Rect2(0.0, 6.0, s.x, 3.0), Color("2e1f14"))
	for py in [24.0, 44.0]:
		c.draw_rect(Rect2(0.0, py, s.x, 2.0), Color("2b1c12"))
		c.draw_rect(Rect2(0.0, py + 2.0, s.x, 1.0), Color(0.76, 0.56, 0.38, 0.14))
	# Perspective longitudinal plank seams & dark iron nail heads (木廊板缝)
	for i in range(1, 14):
		var bx := floorf(s.x * float(i) / 14.0)
		var shift := (float(i) - 7.0) * 3.0
		c.draw_line(Vector2(bx, 6.0), Vector2(bx + shift, s.y), Color(0.11, 0.07, 0.04, 0.42), 1.5)
		c.draw_rect(Rect2(bx - 3.0, 11.0, 2.0, 2.0), Color("1f140d"))
		c.draw_rect(Rect2(bx + 2.0, 11.0, 2.0, 2.0), Color("1f140d"))
	# Subtle recessed dark-cedar yield plaque bed on the far left for hourly income figures (warm glow on hover!)
	var bed_c := Color(0.24, 0.16, 0.09, 0.72) if _veranda_yield_hovered else Color(0.16, 0.10, 0.06, 0.55)
	var rim_c := Color(0.96, 0.80, 0.50, 0.44) if _veranda_yield_hovered else Color(0.86, 0.70, 0.46, 0.22)
	c.draw_rect(Rect2(14.0, 13.0, 224.0, 36.0), bed_c)
	c.draw_rect(Rect2(14.0, 13.0, 224.0, 1.5), rim_c)


func _draw_main_hall_scroll_rollers() -> void:
	# Authentic Protruding Turned Walnut Rollers (出头木轴 + 黄铜軸先) & Handmade Washi Scroll!
	if not is_instance_valid(drawer):
		return
	var c := drawer
	var s := c.size
	if s.x < 80.0 or s.y < 80.0:
		return
	var sheet_l := 14.0
	var sheet_r := s.x - 14.0
	var sheet_w := sheet_r - sheet_l
	var sheet_t := 14.0
	var sheet_b := s.y - 14.0
	var sheet_h := sheet_b - sheet_t
	# Soft multi-layer ambient shadow cast onto the courtyard behind the unrolled scroll
	c.draw_rect(Rect2(sheet_l + 3.0, sheet_t + 6.0, sheet_w, sheet_h), Color(0.05, 0.03, 0.01, 0.34))
	c.draw_rect(Rect2(sheet_l + 1.0, sheet_t + 3.0, sheet_w, sheet_h), Color(0.06, 0.04, 0.02, 0.24))
	# Handmade warm washi paper sheet (宣纸) with subtle left/right edge shade & delicate top/bottom curl AO
	c.draw_rect(Rect2(sheet_l, sheet_t, sheet_w, sheet_h), Color("f4ecd9"))
	c.draw_rect(Rect2(sheet_l, sheet_t, 5.0, sheet_h), Color(0.72, 0.63, 0.48, 0.20))
	c.draw_rect(Rect2(sheet_r - 5.0, sheet_t, 5.0, sheet_h), Color(0.72, 0.63, 0.48, 0.20))
	# Cylindrical rolled-paper shadow just below top roller & above bottom roller
	c.draw_rect(Rect2(sheet_l, sheet_t, sheet_w, 8.0), Color(0.28, 0.20, 0.12, 0.16))
	c.draw_rect(Rect2(sheet_l, sheet_t, sheet_w, 3.0), Color(0.18, 0.12, 0.07, 0.22))
	c.draw_rect(Rect2(sheet_l, sheet_b - 8.0, sheet_w, 8.0), Color(0.28, 0.20, 0.12, 0.15))
	c.draw_rect(Rect2(sheet_l, sheet_b - 3.0, sheet_w, 3.0), Color(0.18, 0.12, 0.07, 0.22))
	# Fine silk brocade mounting bands (表装) along top & bottom edges of washi
	c.draw_rect(Rect2(sheet_l, sheet_t + 2.0, sheet_w, 3.0), Color("8c6645"))
	c.draw_rect(Rect2(sheet_l, sheet_b - 5.0, sheet_w, 3.0), Color("8c6645"))
	# Top & Bottom Protruding Turned Dark-Walnut Scroll Rollers (木轴) with Golden Brass End-Caps (軸先)!
	for ry in [4.0, s.y - 18.0]:
		# Cast shadow under roller
		c.draw_rect(Rect2(2.0, ry + 13.0, s.x - 4.0, 4.0), Color(0.05, 0.03, 0.01, 0.36))
		# Main dark-walnut wooden shaft spanning paper width + protruding 8px each side
		c.draw_rect(Rect2(6.0, ry, s.x - 12.0, 14.0), Color("2b1c12"))
		c.draw_rect(Rect2(7.0, ry + 1.0, s.x - 14.0, 11.0), Color("4a3220"))
		c.draw_rect(Rect2(7.0, ry + 2.0, s.x - 14.0, 3.0), Color("7d5739"))
		c.draw_rect(Rect2(7.0, ry + 3.0, s.x - 14.0, 1.0), Color("a87b54"))
		# Left & Right Brass End-Cap Knobs (黄铜軸先)
		for kx in [0.0, s.x - 9.0]:
			c.draw_rect(Rect2(kx, ry + 1.0, 9.0, 12.0), Color("6e4e1c"))
			c.draw_rect(Rect2(kx + 1.0, ry + 2.0, 7.0, 9.0), Color("c99b42"))
			c.draw_rect(Rect2(kx + 1.0, ry + 3.0, 7.0, 2.5), Color("f7dc8d"))


func _draw_veranda_water_clock() -> void:
	# Sculpted Diegetic Bamboo Water-Clock (竹筒水漏 / 鹿威し) mounted directly onto the cedar veranda!
	if not is_instance_valid(veranda_water_clock):
		return
	var c := veranda_water_clock
	var s := c.size
	if s.x < 60.0 or s.y < 16.0:
		return
	var bam_dp := Color("2e381e")
	var bam_dk := Color("4f6132")
	var bam_md := Color("72874c")
	var bam_hi := Color("a5b874")
	var trough_y := floorf(s.y * 0.5) - 6.0
	var tx := 26.0
	var tw := s.x - 32.0
	var th := 16.0
	# Tiny bamboo spout on the left dripping glistening water into the hollowed trough
	c.draw_rect(Rect2(2.0, trough_y - 9.0, 22.0, 7.0), bam_dp)
	c.draw_rect(Rect2(3.0, trough_y - 8.0, 20.0, 5.0), bam_md)
	c.draw_rect(Rect2(3.0, trough_y - 8.0, 20.0, 1.5), bam_hi)
	var drop_y := trough_y - 2.0 + fposmod(_veranda_elapsed * 22.0, 7.0) if motion_enabled else trough_y + 1.0
	c.draw_rect(Rect2(21.0, floorf(drop_y / 2.0) * 2.0, 3.0, 3.0), Color("b8e6f7"))
	# Soft cast shadow beneath bamboo cylinder onto cedar deck
	c.draw_rect(Rect2(tx, trough_y + th + 2.0, tw, 4.0), Color(0.05, 0.03, 0.01, 0.36))
	# Hollowed bamboo cylinder with cylindrical shading (soft dark-olive outline, NOT harsh black!)
	c.draw_rect(Rect2(tx - 1.0, trough_y - 1.0, tw + 2.0, th + 2.0), bam_dp)
	c.draw_rect(Rect2(tx, trough_y, tw, th), bam_dk)
	c.draw_rect(Rect2(tx, trough_y, tw, 3.0), bam_hi)
	c.draw_rect(Rect2(tx, trough_y + th - 2.0, tw, 2.0), bam_dp)
	# Recessed interior water channel with glistening surface highlight
	var ch_x := tx + 5.0
	var ch_w := tw - 10.0
	c.draw_rect(Rect2(ch_x, trough_y + 4.0, ch_w, 8.0), Color("221a12"))
	var fill_w := floorf(ch_w * _veranda_frac / 2.0) * 2.0
	if fill_w > 0.0:
		var water_c := Color("69a5bd").lerp(Color("f5cb6c"), _veranda_splash * 0.85)
		var glint_c := Color("c8edfa").lerp(Color("fff6d1"), _veranda_splash * 0.90)
		c.draw_rect(Rect2(ch_x, trough_y + 4.0, fill_w, 8.0), water_c)
		c.draw_rect(Rect2(ch_x, trough_y + 4.0, fill_w, 2.0), glint_c)
		# Crisp bright meniscus wave right at leading water edge
		c.draw_rect(Rect2(ch_x + maxf(0.0, fill_w - 2.0), trough_y + 4.0, 2.0, 8.0), glint_c)
	# Sculpted bamboo node rings & central cedar rocker fulcrum stand
	for q in [0.25, 0.50, 0.75]:
		var nx := floorf((ch_x + ch_w * q) / 2.0) * 2.0
		c.draw_rect(Rect2(nx, trough_y - 1.0, 2.0, th + 2.0), bam_dp)
		c.draw_rect(Rect2(nx + 2.0, trough_y, 1.5, th), bam_hi)
	var fulc_x := floorf((ch_x + ch_w * 0.5) / 2.0) * 2.0
	c.draw_rect(Rect2(fulc_x - 6.0, trough_y + th + 1.0, 14.0, 5.0), Color("291b12"))
	c.draw_rect(Rect2(fulc_x - 4.0, trough_y + th + 1.0, 10.0, 3.0), Color("704f35"))


func _draw_scroll_seal_stamp() -> void:
	if _scroll_stamp_alpha <= 0.01 or not is_instance_valid(_scroll_stamp_overlay):
		return
	var c := _scroll_stamp_overlay
	var a := clampf(_scroll_stamp_alpha, 0.0, 1.0)
	var sz := 44.0
	var r := Rect2(c.size.x - sz - 14.0, 12.0, sz, sz)
	var col := Color(0.66, 0.22, 0.16, a * 0.86)
	c.draw_rect(r, col, false, 3.0)
	c.draw_rect(r.grow(-4.0), Color(col.r, col.g, col.b, a * 0.20))
	var fnt: Font = preload("res://scripts/views/typography.gd").HEADING
	c.draw_string(fnt, Vector2(r.position.x + 8.0, r.position.y + 29.0), "普请", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
