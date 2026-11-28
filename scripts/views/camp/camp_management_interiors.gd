class_name CampManagementInteriors
extends RefCounted
## Builds CampManagement's 5 room interiors (Main Hall drawer, Storehouse, Tea House, Tea Veranda, Shop), top room bar, preview bar, and courtyard hotspots.
## Stateless static builder operating on host: Control (zero RefCounted back-references).

const CampContract = preload("res://scripts/contracts/camp_contract.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const LevelBadge = preload("res://scripts/views/shared/level_badge.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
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

static func _add_hall_income_rate(income: HBoxContainer, resource: String) -> Label:
	var rate := HBoxContainer.new()
	rate.name = resource.capitalize()
	rate.add_theme_constant_override("separation", 3)
	income.add_child(rate)

	var amount := _hall_income_label("")
	rate.add_child(amount)
	rate.add_child(UI.texture_rect(UI.resource_icon(resource), 14))
	rate.add_child(_hall_income_label(GameText.camp_ui("camp_management_interiors.add_hall_income_rate")))
	return amount


static func _hall_income_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.theme_type_variation = "CaptionLabel"
	label.add_theme_color_override("font_color", ESTATE_SAND)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


static func _build_main_hall_wood_drawer(host: Control) -> void:
	# True Protruding Wooden-Roller Unrolled Washi Scroll ("真·出头木轴和纸普请卷轴"):
	# Protruding top & bottom cylindrical walnut rollers with brass end-caps (軸先) + handmade washi sheet (no box frame!).
	host.drawer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var scroll_pad := StyleBoxEmpty.new()
	scroll_pad.content_margin_left = 28.0
	scroll_pad.content_margin_right = 28.0
	scroll_pad.content_margin_top = 30.0
	scroll_pad.content_margin_bottom = 35.0
	host.drawer.add_theme_stylebox_override("panel", scroll_pad)
	host.drawer.draw.connect(host._draw_main_hall_scroll_rollers)
	var drawer_body: VBoxContainer = host.get_node("Drawer/Body")
	drawer_body.add_theme_constant_override("separation", 8)

	# Scroll ink header directly on the top of the unrolled washi sheet (zero dark box frame!)
	var header_node: HBoxContainer = host.get_node("Drawer/Body/DrawerHeader")
	var hdr_col := VBoxContainer.new()
	hdr_col.name = "ScrollInkHeader"
	hdr_col.add_theme_constant_override("separation", 2)
	host._scroll_hdr_col = hdr_col
	drawer_body.add_child(hdr_col)
	drawer_body.move_child(hdr_col, 0)
	header_node.reparent(hdr_col, false)

	host.drawer_title.text = "Lv.1 → 2"
	host.drawer_title.add_theme_color_override("font_color", ESTATE_IVORY)
	host.drawer_title.add_theme_font_size_override("font_size", 23)
	host.drawer_close.visible = false

	var income := HBoxContainer.new()
	income.name = "MainHallIncome"
	income.add_theme_constant_override("separation", 0)
	hdr_col.add_child(income)
	host.main_hall_gold_rate = _add_hall_income_rate(income, "gold")
	income.add_child(_hall_income_label(CopyFormat.META_SPACE))
	host.main_hall_wood_rate = _add_hall_income_rate(income, "wood")

	var ink_rule := ColorRect.new()
	ink_rule.custom_minimum_size = Vector2(0, 1)
	ink_rule.color = Color(0.45, 0.34, 0.22, 0.24)
	hdr_col.add_child(ink_rule)

	# Scroll body directly on the handmade washi sheet (tight 5px heading-to-content rhythm, 12px section breathing, 18px symmetric action gap)
	host.expansion_scroll.visible = true
	host.expansion.add_theme_constant_override("separation", 5)

	# Animated stamped vermilion "普请" seal mark overlaid on the scroll corner upon expansion
	host._scroll_stamp_overlay = Control.new()
	host._scroll_stamp_overlay.name = "ScrollSealStamp"
	host._scroll_stamp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	host._scroll_stamp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._scroll_stamp_overlay.draw.connect(host._draw_scroll_seal_stamp)
	host.drawer.add_child(host._scroll_stamp_overlay)

	host.expansion.get_node("NextLevel").add_theme_color_override("font_color", ESTATE_IVORY)
	host.expansion.get_node("Benefit").add_theme_color_override("font_color", ESTATE_SAND)
	host.expansion.get_node("CapacityHeading").text = GameText.camp_ui("camp_management_interiors.build_main_hall_wood_drawer.text")
	host.expansion.get_node("CapacityHeading").add_theme_color_override("font_color", UI.SEAL)
	host.expansion.get_node("CostHeading").text = GameText.camp_ui("camp_management_interiors.build_main_hall_wood_drawer.text_2")
	host.expansion.get_node("CostHeading").add_theme_color_override("font_color", UI.SEAL)
	host.expansion.get_node("CampReason").add_theme_color_override("default_color", ESTATE_ALERT)

	# Keep LevelTransition node cleanly hidden (scroll header already displays Lv.X → Y once!)
	var transition := HBoxContainer.new()
	transition.name = "LevelTransition"
	transition.visible = false
	host.expansion.add_child(transition)
	host.expansion.move_child(transition, host.expansion.get_node("NextLevel").get_index() + 1)
	host.next_badge = LevelBadge.new()
	transition.add_child(host.next_badge)

	# Unified 2x2 capacity grid styled with recessed bamboo_slot inlays (NO tiny crowded LV badge on Training!)
	host.training_badge = LevelBadge.new()
	host.training_badge.visible = false
	host.capacity_grid.get_node("Training/Body").add_child(host.training_badge)
	host.capacity_grid.get_node("Training/Body/Value").show()
	# Balance the lower lining digits and arrows against the centered CJK captions.
	var capacity_value_font := UI.Typography.SECTION.duplicate() as FontVariation
	capacity_value_font.spacing_top = -2
	capacity_value_font.spacing_bottom = 2
	for tile in host.capacity_grid.get_children():
		tile.add_theme_stylebox_override("panel", UI.padded_ornament("ebe0ca", "966e46", 9.0, 6.0, "panel", false, "bamboo_slot"))
		tile.get_node("Body").add_theme_constant_override("separation", 6)
		var caption: Label = tile.get_node("Body/Caption")
		UI.Typography.apply(caption, &"caption")
		caption.add_theme_color_override("font_color", ESTATE_SAND)
		var value_label: Label = tile.get_node("Body/Value")
		UI.Typography.apply(value_label, &"section")
		value_label.add_theme_font_override("font", capacity_value_font)
		value_label.add_theme_color_override("font_color", ESTATE_IVORY)
		tile.focus_mode = Control.FOCUS_NONE
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		for child in tile.find_children("*", "Control", true, false):
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if String(tile.name) == "Roster":
			host._focusable(tile, ESTATE_GOLD)
			tile.focus_mode = Control.FOCUS_NONE
			tile.mouse_entered.connect(func():
				if host._roster_can_recruit:
					tile.add_theme_stylebox_override("panel", UI.padded_ornament("f5ecd8", "c49458", 9.0, 6.0, "panel", false, "bamboo_slot")))
			tile.mouse_exited.connect(func():
				tile.add_theme_stylebox_override("panel", UI.padded_ornament("ebe0ca", "966e46", 9.0, 6.0, "panel", false, "bamboo_slot")))
			tile.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and host._roster_can_recruit:
					host.sound_requested.emit("wood")
					host.open_drawer("visitors"))

	# Section breathing spacer (5 + 2 + 5 = 12px between Costs/Gate and 规模) & symmetric action spacer (5 + 8 + 5 = 18px above seal)
	host._scale_section_gap = Control.new()
	host._scale_section_gap.name = "ScaleSectionGap"
	host._scale_section_gap.custom_minimum_size = Vector2(0, 2)
	host._scale_section_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.expansion.add_child(host._scale_section_gap)
	host.expansion.move_child(host._scale_section_gap, host.expansion.get_node("CapacityHeading").get_index())

	# Physical Hand-Carved Vermilion Hanko Seal ("手雕朱文落款印 · 扩建") & Military Edict ("墨印军令签") on scroll!
	var upgrade_btn: Button = host.expansion.get_node("CampUpgrade")
	var expedition_btn: Button = host.expansion.get_node("Expedition")
	host._action_top_gap = Control.new()
	host._action_top_gap.name = "ActionTopGap"
	host._action_top_gap.custom_minimum_size = Vector2(0, 8)
	host._action_top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.expansion.add_child(host._action_top_gap)
	host.expansion.move_child(host._action_top_gap, host.expansion.get_child_count() - 1)
	host.expansion.move_child(upgrade_btn, host.expansion.get_child_count() - 1)
	host.expansion.move_child(expedition_btn, host.expansion.get_child_count() - 1)
	upgrade_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	upgrade_btn.custom_minimum_size = Vector2(152, 40)
	upgrade_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	upgrade_btn.set_meta("ui_custom_feedback", true)
	upgrade_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_hanko_seal(upgrade_btn)
	expedition_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	expedition_btn.custom_minimum_size = Vector2(168, 40)
	expedition_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	expedition_btn.set_meta("ui_custom_feedback", true)
	CraftButtons.style_expedition_edict(expedition_btn)
	UI.button_icon(expedition_btn, "map", 16)
	for tile in host.capacity_grid.get_children():
		var ic: CanvasItem = tile.get_node_or_null("Body/Icon")
		if ic != null:
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	host.visitors_panel.visible = false
	host.store_panel.visible = false


static func _build_storehouse_interior(host: Control) -> void:
	# Full-bleed 1120x700 Kura Storehouse container
	host.storehouse_view = Control.new()
	host.storehouse_view.name = "StorehouseView"
	host.storehouse_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.storehouse_view.visible = false
	host.storehouse_view.clip_contents = true
	host.add_child(host.storehouse_view)

	host.storehouse_stage = StorehouseStage.new()
	host.storehouse_stage.name = "StorehouseStage"
	host.storehouse_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.storehouse_stage.shelf_selected.connect(host._on_shelf_selected)
	host.storehouse_stage.bay_hovered.connect(host._sync_storehouse_bay_hover)
	host.storehouse_stage.cart_interacted.connect(func(): host.sound_requested.emit("cart_roll"))
	host.storehouse_stage.doorway_exit_requested.connect(func():
		host.sound_requested.emit("wood")
		host.open_drawer(""))
	host.storehouse_view.add_child(host.storehouse_stage)

	# Replace old HFlowContainer materials with our custom diegetic Container mounted directly onto the 7 Kura shelves!
	var legacy_materials: Variant = host.get_node("Drawer/Body/StorePanel/Scroll/Materials")
	if legacy_materials != null:
		legacy_materials.visible = false
	var bay_container := StorehouseBayContainer.new()
	bay_container.name = "Materials"
	bay_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	bay_container.rect_provider = func(res_id: String) -> Rect2:
		return host.storehouse_stage.plaque_rect(res_id)
	host.storehouse_view.add_child(bay_container)
	host.materials = bay_container

	# Matching diegetic wooden tally plaque for Gold Coffer bay (kept outside `materials` so `materials` has strictly 7 children)
	host.gold_plaque = CampManagementPresenter._create_bay_plaque(host, "gold", GameText.camp_ui("almanac_chrome.blessing_text"))
	host.gold_plaque.name = "GoldBayPlaque"
	host.storehouse_view.add_child(host.gold_plaque)

	# Scheduled visiting neighbors patrolling the foreground cedar corridor of 土藏库房 (clear of all 8 bays & doorway!)
	host.storehouse_neighbors = VenueNeighbors.new()
	host.storehouse_neighbors.name = "StorehouseNeighbors"
	host.storehouse_neighbors.configure_venue("storehouse", [
		{"x_min": 0.14, "x_max": 0.34, "y": 0.946, "speed": 18.0, "phase": 0.5},
		{"x_min": 0.42, "x_max": 0.64, "y": 0.952, "speed": 22.0, "phase": 1.9},
		{"x_min": 0.70, "x_max": 0.88, "y": 0.944, "speed": 17.0, "phase": 3.1},
	], false, 2.0)
	host.storehouse_neighbors.npc_interact_requested.connect(func(npc_id: String, verb: String):
		host.sound_requested.emit("wood")
		if verb.begins_with("venue:") and host.storehouse_stage != null:
			host.storehouse_stage.jostle_cart()
		host.npc_interact_requested.emit(npc_id, verb))
	host.storehouse_neighbors.codex_jump_requested.connect(func(npc_id: String):
		host.sound_requested.emit("wood")
		host.npc_codex_requested.emit(npc_id))
	host.storehouse_neighbors.veranda_jump_requested.connect(func(npc_id: String):
		host.sound_requested.emit("wood")
		host.open_neighbor(npc_id, false))
	host.storehouse_view.add_child(host.storehouse_neighbors)

	# Keep old ShowOfflineButton hidden (replaced by top-left "账簿" wooden plaque popover!)
	var old_offline: Button = host.store_panel.get_node("TopBar/ShowOfflineButton")
	old_offline.visible = false

	# Dismiss backdrop + sleek Dark-Walnut Wooden "账簿" Popover
	host.ledger_dismiss = Control.new()
	host.ledger_dismiss.name = "LedgerDismiss"
	host.ledger_dismiss.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.ledger_dismiss.visible = false
	host.ledger_dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	host.ledger_dismiss.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			host.set_ledger_open(false))
	host.storehouse_view.add_child(host.ledger_dismiss)

	host.ledger_popover = PanelContainer.new()
	host.ledger_popover.name = "LedgerPopover"
	host.ledger_popover.visible = false
	host.ledger_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	host.ledger_popover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.ledger_popover.custom_minimum_size = Vector2(328.0, 0.0)
	host.ledger_popover.add_theme_stylebox_override("panel", UI.padded_ornament("3b291cf7", "8c6645", 10.0, 10.0, "panel", false, "wood_drawer"))
	host.storehouse_view.add_child(host.ledger_popover)

	var pop_col := VBoxContainer.new()
	pop_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pop_col.add_theme_constant_override("separation", 8)
	host.ledger_popover.add_child(pop_col)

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
	pop_title.text = GameText.camp_ui("camp_management_interiors.build_storehouse_interior.pop_title_text")
	pop_title.theme_type_variation = "SectionLabel"
	pop_title.add_theme_color_override("font_color", WOOD_IVORY)
	pop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_hdr_row.add_child(pop_title)
	var pop_close := Button.new()
	pop_close.text = "×"
	pop_close.custom_minimum_size = Vector2(24, 24)
	pop_close.focus_mode = Control.FOCUS_NONE
	pop_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pop_close.set_meta("ui_custom_audio", true)
	CraftButtons.style_quiet_close(pop_close)
	pop_close.pressed.connect(func():
		host.sound_requested.emit("paper")
		host.set_ledger_open(false))
	pop_hdr_row.add_child(pop_close)

	var pop_sheet := PanelContainer.new()
	pop_sheet.add_theme_stylebox_override("panel", UI.padded_ornament("f3ebd7", "9c734b", 10.0, 9.0, "panel", false, "washi_inlay"))
	pop_col.add_child(pop_sheet)

	host.ledger_body = VBoxContainer.new()
	host.ledger_body.add_theme_constant_override("separation", 7)
	pop_sheet.add_child(host.ledger_body)

	host.ledger_summary_label = Label.new()
	host.ledger_summary_label.theme_type_variation = "CaptionLabel"
	host.ledger_summary_label.add_theme_color_override("font_color", ESTATE_SAND)
	host.ledger_summary_label.custom_minimum_size = Vector2(288.0, 0.0)
	host.ledger_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.ledger_summary_label.add_theme_constant_override("line_spacing", 4)
	host.ledger_body.add_child(host.ledger_summary_label)

	host.ledger_entries_box = VBoxContainer.new()
	host.ledger_entries_box.add_theme_constant_override("separation", 4)
	host.ledger_body.add_child(host.ledger_entries_box)

	var footer := HBoxContainer.new()
	footer.name = "LedgerFooter"
	host.ledger_body.add_child(footer)

	host.ledger_caravan_link = Button.new()
	host.ledger_caravan_link.name = "LedgerCaravanLink"
	host.ledger_caravan_link.text = GameText.camp_ui("camp_management_interiors.build_storehouse_interior.host_ledger_caravan_link_text")
	host.ledger_caravan_link.flat = true
	host.ledger_caravan_link.theme_type_variation = "CaptionQuietButton"
	host.ledger_caravan_link.focus_mode = Control.FOCUS_NONE
	host.ledger_caravan_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.ledger_caravan_link.set_meta("ui_custom_audio", true)
	host.ledger_caravan_link.add_theme_color_override("font_color", UI.SEAL)
	host.ledger_caravan_link.hide()
	host.ledger_caravan_link.pressed.connect(func():
		host.sound_requested.emit("wood")
		host.set_ledger_open(false)
		host.open_shop_station("caravan"))
	footer.add_child(host.ledger_caravan_link)
	footer.add_spacer(false)

	var smelt_link := Button.new()
	smelt_link.name = "LedgerSmeltLink"
	smelt_link.text = GameText.camp_ui("camp_management_interiors.build_storehouse_interior.smelt_link_text")
	smelt_link.flat = true
	smelt_link.theme_type_variation = "CaptionQuietButton"
	smelt_link.focus_mode = Control.FOCUS_NONE
	smelt_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	smelt_link.set_meta("ui_custom_audio", true)
	smelt_link.set_meta("ui_custom_feedback", true)
	smelt_link.add_theme_color_override("font_color", ESTATE_GOLD)
	smelt_link.add_theme_color_override("font_hover_color", UI.SEAL)
	smelt_link.pressed.connect(func():
		host.sound_requested.emit("wood")
		host.set_ledger_open(false)
		host.forge_smelt_requested.emit(host._focused_smelt_mat if not host._focused_smelt_mat.is_empty() else "iron"))
	footer.add_child(smelt_link)
	var normal_style := smelt_link.get_theme_stylebox("normal")
	for state in ["hover", "pressed", "hover_pressed"]:
		smelt_link.add_theme_stylebox_override(state, normal_style)

	host.storehouse_stage.resized.connect(host._layout_storehouse_overlays)


static func _build_teahouse_interior(host: Control) -> void:
	host.teahouse_view = Control.new()
	host.teahouse_view.name = "TeahouseView"
	host.teahouse_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.teahouse_view.visible = false
	host.teahouse_view.clip_contents = true
	host.add_child(host.teahouse_view)

	host.teahouse_stage = TeahouseStage.new()
	host.teahouse_stage.name = "TeahouseStage"
	host.teahouse_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.teahouse_stage.candidate_clicked.connect(host._on_teahouse_candidate_clicked)
	host.teahouse_stage.empty_clicked.connect(host._on_teahouse_empty_clicked)
	host.teahouse_stage.prop_interacted.connect(func(kind: String): host.sound_requested.emit(kind))
	host.teahouse_stage.doorway_exit_requested.connect(func(): host.open_drawer(""))
	host.teahouse_view.add_child(host.teahouse_stage)

	# Scheduled visiting neighbors strolling the front veranda edge of 招贤茶寮 (clear of candidates & right 招贤帖 drawer!)
	host.teahouse_neighbors = VenueNeighbors.new()
	host.teahouse_neighbors.name = "TeahouseNeighbors"
	host.teahouse_neighbors.configure_venue("teahouse", [
		{"x_min": 0.21, "x_max": 0.34, "y": 0.946, "speed": 16.0, "phase": 0.7},
		{"x_min": 0.40, "x_max": 0.54, "y": 0.950, "speed": 20.0, "phase": 2.1},
		{"x_min": 0.59, "x_max": 0.72, "y": 0.946, "speed": 18.0, "phase": 3.3},
	], false, 2.0)
	host.teahouse_neighbors.npc_interact_requested.connect(func(npc_id: String, verb: String):
		host.sound_requested.emit("wood" if verb == "wake" else "paper")
		host.npc_interact_requested.emit(npc_id, verb))
	host.teahouse_neighbors.codex_jump_requested.connect(func(npc_id: String):
		host.sound_requested.emit("wood")
		host.npc_codex_requested.emit(npc_id))
	host.teahouse_neighbors.veranda_jump_requested.connect(func(npc_id: String):
		host.sound_requested.emit("wood")
		host.open_neighbor(npc_id, false))
	host.teahouse_view.add_child(host.teahouse_neighbors)

	# Right slide-out container for dark-walnut "招贤帖" drawer
	host.recruit_drawer_slot = Control.new()
	host.recruit_drawer_slot.name = "RecruitDrawerSlot"
	host.recruit_drawer_slot.visible = false
	host.recruit_drawer_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.teahouse_view.add_child(host.recruit_drawer_slot)

	host.recruit_dossier = RecruitDossier.new()
	host.recruit_dossier.name = "CandidateDossier"
	host.recruit_dossier.minimum_size_changed.connect(host._layout_recruit_drawer)
	host.recruit_dossier.recruit_requested.connect(host._on_teahouse_recruit_requested)
	host.recruit_dossier.expansion_requested.connect(func():
		host.sound_requested.emit("wood")
		host.open_drawer("expansion"))
	host.recruit_dossier.material_requested.connect(host._jump_to_storehouse_bay)
	host.recruit_dossier.cycle_requested.connect(host.step_teahouse_candidate)
	host.recruit_dossier.close_requested.connect(func():
		host.sound_requested.emit("paper")
		host.set_recruit_drawer_open(false, true))
	host.recruit_drawer_slot.add_child(host.recruit_dossier)


static func _build_neighbors_interior(host: Control) -> void:
	host.neighbors_panel = CampNpcPanel.new()
	host.neighbors_panel.name = "NeighborsPanel"
	host.neighbors_panel.visible = false
	host.neighbors_panel.interact_requested.connect(func(npc_id: String, verb: String):
		host.npc_interact_requested.emit(npc_id, verb))
	host.neighbors_panel.codex_jump_requested.connect(func(npc_id: String):
		host.npc_codex_requested.emit(npc_id))
	host.neighbors_panel.sound_requested.connect(func(kind: String):
		host.sound_requested.emit(kind))
	host.add_child(host.neighbors_panel)

	host.courtyard_neighbors = CourtyardNeighbors.new()
	host.courtyard_neighbors.name = "CourtyardNeighbors"
	host.courtyard_neighbors.npc_interact_requested.connect(func(npc_id: String, verb: String):
		host.sound_requested.emit("wood" if verb == "wake" else "paper")
		host.npc_interact_requested.emit(npc_id, verb))
	host.courtyard_neighbors.codex_jump_requested.connect(func(npc_id: String):
		host.sound_requested.emit("wood")
		host.npc_codex_requested.emit(npc_id))
	host.courtyard_neighbors.neighbor_veranda_requested.connect(func(npc_id: String):
		host.sound_requested.emit("wood")
		host.open_neighbor(npc_id, false))
	host.stage.add_child(host.courtyard_neighbors)

	host.welcome_ceremony = WelcomeCeremony.new()
	host.welcome_ceremony.name = "CampWelcomeCeremony"
	host.welcome_ceremony.welcome_acknowledged.connect(func(tier: int):
		host._acked_welcome_tiers[tier] = true
		host.sound_requested.emit("paper")
		host.npc_welcome_acknowledged.emit(tier))
	host.welcome_ceremony.newcomer_visit_requested.connect(func(npc_id: String, tier: int):
		host._acked_welcome_tiers[tier] = true
		host.sound_requested.emit("wood")
		host.open_neighbor(npc_id, false))
	host.add_child(host.welcome_ceremony)


static func _build_shop_interior(host: Control) -> void:
	if host.shop_panel != null:
		return
	var panel: Control = ShopPageScene.instantiate()
	host.bind_shop_panel(panel)



static func _build_room_top_bar(host: Control) -> void:
	host.room_top_bar = HBoxContainer.new()
	host.room_top_bar.name = "RoomTopBar"
	host.room_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	host.room_top_bar.offset_left = 14.0
	host.room_top_bar.offset_top = 10.0
	host.room_top_bar.offset_right = -14.0
	host.room_top_bar.offset_bottom = 48.0
	host.room_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.room_top_bar.add_theme_constant_override("separation", 8)
	host.room_top_bar.visible = false
	host.add_child(host.room_top_bar)

	# Top-left: Left-chamfered cedar gate-pass ("左削归庭通行札 · 庭院" — silhouette alone conveys return, zero duplicate icon!)
	host.back_to_courtyard_btn = _create_wood_nav_button(host, "BackToCourtyard", GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_back_to_courtyard_btn"), GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_back_to_courtyard_btn_2"))
	host.back_to_courtyard_btn.custom_minimum_size = Vector2(72, 32)
	host.back_to_courtyard_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	CraftButtons.style_return_pass(host.back_to_courtyard_btn)
	host.back_to_courtyard_btn.pressed.connect(func():
		host.sound_requested.emit("wood")
		host.open_drawer(""))
	host.room_top_bar.add_child(host.back_to_courtyard_btn)

	# Storehouse-only top-left stab-bound ledger tag ("和缀书脊账簿札 · 账簿" — spine alone conveys book, zero duplicate icon!)
	host.ledger_btn = _create_wood_nav_button(host, "LedgerButton", GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_ledger_btn"), GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_ledger_btn_2"))
	host.ledger_btn.custom_minimum_size = Vector2(72, 32)
	host.ledger_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	CraftButtons.style_ledger_tag(host.ledger_btn, false)
	host.ledger_btn.visible = false
	host.ledger_btn.pressed.connect(func():
		host.sound_requested.emit("paper")
		host.set_ledger_open(not host.ledger_open))
	host.room_top_bar.add_child(host.ledger_btn)

	# Tea House-only minimal roster cap plaque ("3/4" / "4/4 ›" — matching stepped cedar, zero old corner-dot clutter!)
	host.roster_cap_plaque = PanelContainer.new()
	host.roster_cap_plaque.name = "RosterCapPlaque"
	host.roster_cap_plaque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.roster_cap_plaque.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	host.roster_cap_plaque.custom_minimum_size = Vector2(0, 32)
	host.roster_cap_plaque.mouse_filter = Control.MOUSE_FILTER_STOP
	CraftButtons.style_cap_plaque(host.roster_cap_plaque, false)
	host.roster_cap_plaque.visible = false
	host.roster_cap_plaque.mouse_entered.connect(func():
		if host._roster_full:
			CraftButtons.style_cap_plaque(host.roster_cap_plaque, true))
	host.roster_cap_plaque.mouse_exited.connect(func():
		CraftButtons.style_cap_plaque(host.roster_cap_plaque, false))
	host.roster_cap_plaque.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and host._roster_full:
			host.sound_requested.emit("wood")
			host.open_drawer("expansion"))
	host.room_top_bar.add_child(host.roster_cap_plaque)

	var cap_row := HBoxContainer.new()
	cap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_row.add_theme_constant_override("separation", 5)
	host.roster_cap_plaque.add_child(cap_row)
	cap_row.add_child(UI.icon_rect("member", 15, &"dark_color"))
	host.roster_cap_label = Label.new()
	host.roster_cap_label.name = "RosterCapValue"
	host.roster_cap_label.theme_type_variation = "CaptionLabel"
	host.roster_cap_label.add_theme_color_override("font_color", WOOD_IVORY)
	host.roster_cap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_row.add_child(host.roster_cap_label)
	host.roster_cap_arrow = Label.new()
	host.roster_cap_arrow.name = "RosterCapArrow"
	host.roster_cap_arrow.text = "›"
	host.roster_cap_arrow.theme_type_variation = "CaptionLabel"
	host.roster_cap_arrow.add_theme_color_override("font_color", Color("f4b094"))
	host.roster_cap_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.roster_cap_arrow.visible = false
	cap_row.add_child(host.roster_cap_arrow)

	# Reparent `swap` (game.lobby_header) right into Tea House top-left bar as a clean stepped cedar tag!
	host.swap.reparent(host.room_top_bar, false)
	host.swap.visible = false
	host.swap.custom_minimum_size = Vector2(104, 32)
	host.swap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	host.swap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.swap.focus_mode = Control.FOCUS_ALL
	host.swap.set_meta("ui_custom_feedback", true)
	host.swap.set_meta("ui_custom_audio", true)
	CraftButtons.style_refresh_tag(host.swap)
	host.swap.pressed.connect(func():
		host.sound_requested.emit("paper")
		if host.teahouse_stage != null:
			host.teahouse_stage.play_refresh_sway())

	host.invite_tea_btn = Button.new()
	host.invite_tea_btn.name = "RecruitInviteButton"
	host.invite_tea_btn.text = GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_invite_tea_btn_text")
	host.invite_tea_btn.visible = false
	host.invite_tea_btn.custom_minimum_size = Vector2(118, 32)
	host.invite_tea_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	host.invite_tea_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.invite_tea_btn.focus_mode = Control.FOCUS_NONE
	host.invite_tea_btn.set_meta("ui_custom_feedback", true)
	host.invite_tea_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_refresh_tag(host.invite_tea_btn)
	host.invite_tea_btn.add_theme_color_override("font_color", Color("f7dd9c"))
	host.invite_tea_btn.tooltip_text = CopyCatalog.CAMP["recruit_invite_tip"]
	host.invite_tea_btn.pressed.connect(func():
		host.sound_requested.emit("seal")
		if host.teahouse_stage != null:
			host.teahouse_stage.play_refresh_sway()
		host.bag_item_use_requested.emit("recruit_invite"))
	host.room_top_bar.add_child(host.invite_tea_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.room_top_bar.add_child(spacer)

	# Top-right: Unified cedar eave rail + 3 hanging wooden name-tags ("檐下悬木名札：库房 · 主殿 · 招贤")!
	host.room_switcher = HBoxContainer.new()
	host.room_switcher.name = "RoomSwitcher"
	host.room_switcher.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.room_switcher.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	host.room_switcher.add_theme_constant_override("separation", 7)
	host.room_switcher.draw.connect(func(): CraftButtons.draw_eave_rail(host.room_switcher))
	host.room_top_bar.add_child(host.room_switcher)

	for spec in [
		["store", "wood", Glossary.camp_hall_name("store")],
		["expansion", "camp", Glossary.camp_hall_name("expansion")],
		["visitors", "recruit", Glossary.camp_hall_name("visitors")],
		["neighbors", "tea", Glossary.camp_hall_name("neighbors")],
		["shop", "shop", Glossary.camp_hall_name("shop")],
	]:
		var key: String = spec[0]
		var icon_key: String = spec[1]
		var btn := _create_wood_nav_button(host, "RoomSwitch_" + key, "", spec[2])
		btn.custom_minimum_size = Vector2(46, 40)
		btn.toggle_mode = true
		UI.button_icon(btn, icon_key, 20, &"dark_color")
		CraftButtons.style_room_charm(btn, false)
		btn.mouse_entered.connect(func():
			if host.active_drawer != key:
				host.sound_requested.emit("ema_hover"))
		btn.pressed.connect(func():
			host.sound_requested.emit("wood")
			host.toggle_drawer(key))
		host.room_switcher.add_child(btn)
		host.room_switch_buttons[key] = btn
		if key == "expansion":
			host._switcher_expand_dot = _create_vermilion_dot(host, "SwitcherExpandDot")
			btn.add_child(host._switcher_expand_dot)
			host._switcher_expand_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._switcher_expand_dot.offset_left = -10.0
			host._switcher_expand_dot.offset_top = 8.0
			host._switcher_expand_dot.offset_right = -4.0
			host._switcher_expand_dot.offset_bottom = 14.0
		elif key == "neighbors":
			host._switcher_neighbors_dot = _create_amber_dot(host, "SwitcherNeighborsDot")
			btn.add_child(host._switcher_neighbors_dot)
			host._switcher_neighbors_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._switcher_neighbors_dot.offset_left = -10.0
			host._switcher_neighbors_dot.offset_top = 8.0
			host._switcher_neighbors_dot.offset_right = -4.0
			host._switcher_neighbors_dot.offset_bottom = 14.0
		elif key == "store":
			host._switcher_mithril_dot = _create_azure_dot(host, "SwitcherMithrilDot")
			btn.add_child(host._switcher_mithril_dot)
			host._switcher_mithril_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._switcher_mithril_dot.offset_left = -10.0
			host._switcher_mithril_dot.offset_top = 8.0
			host._switcher_mithril_dot.offset_right = -4.0
			host._switcher_mithril_dot.offset_bottom = 14.0
		elif key == "shop":
			host._switcher_shop_dot = _create_amber_dot(host, "SwitcherShopDot")
			btn.add_child(host._switcher_shop_dot)
			host._switcher_shop_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._switcher_shop_dot.offset_left = -10.0
			host._switcher_shop_dot.offset_top = 8.0
			host._switcher_shop_dot.offset_right = -4.0
			host._switcher_shop_dot.offset_bottom = 14.0


static func _create_vermilion_dot(host: Control, node_name: String) -> Control:
	var dot := Control.new()
	dot.name = node_name
	dot.custom_minimum_size = Vector2(5, 5)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	dot.draw.connect(func():
		dot.draw_rect(Rect2(0.0, 0.0, 5.0, 5.0), Color("36130ec0"))
		dot.draw_rect(Rect2(1.0, 1.0, 3.0, 3.0), Color("cc4d39"))
		dot.draw_rect(Rect2(1.0, 1.0, 1.5, 1.0), Color("f2d58f", 0.8)))
	return dot


static func _create_azure_dot(host: Control, node_name: String) -> Control:
	var dot := Control.new()
	dot.name = node_name
	dot.custom_minimum_size = Vector2(5, 5)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	dot.draw.connect(func():
		dot.draw_rect(Rect2(0.0, 0.0, 5.0, 5.0), Color("13273dc0"))
		dot.draw_rect(Rect2(1.0, 1.0, 3.0, 3.0), Color("68aed9"))
		dot.draw_rect(Rect2(1.0, 1.0, 1.5, 1.0), Color("e0f2fc", 0.8)))
	return dot


static func _create_amber_dot(host: Control, node_name: String) -> Control:
	var dot := Control.new()
	dot.name = node_name
	dot.custom_minimum_size = Vector2(5, 5)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	dot.draw.connect(func():
		dot.draw_rect(Rect2(0.0, 0.0, 5.0, 5.0), Color("3d2208c0"))
		dot.draw_rect(Rect2(1.0, 1.0, 3.0, 3.0), Color("dfa242"))
		dot.draw_rect(Rect2(1.0, 1.0, 1.5, 1.0), Color("faebc0", 0.8)))
	return dot


static func _build_preview_bar(host: Control) -> void:
	# Single restrained wooden flip-tag ("蓝图" ↔ "当前") — eliminates dual-button clutter & auto-hides at max tier!
	host.preview_bar = HBoxContainer.new()
	host.preview_bar.name = "PreviewBar"
	host.preview_bar.add_theme_constant_override("separation", 6)
	host.preview_bar.visible = false
	host.add_child(host.preview_bar)
	host.preview_current_btn = _create_wood_nav_button(host, "PreviewCurrent", GameText.camp_ui("camp_management.sync_preview_pills.preview_next_btn_text"), GameText.camp_ui("camp_management_interiors.build_preview_bar.host_preview_current_btn"))
	host.preview_current_btn.visible = false
	host.preview_current_btn.pressed.connect(func(): host._set_hall_preview(false))
	host.preview_bar.add_child(host.preview_current_btn)
	host.preview_next_btn = _create_wood_nav_button(host, "PreviewNext", GameText.camp_ui("camp_management.sync_preview_pills.preview_next_btn_text_2"), GameText.camp_ui("camp_management_interiors.build_preview_bar.host_preview_next_btn"))
	host.preview_next_btn.custom_minimum_size = Vector2(92, 30)
	host.preview_next_btn.pressed.connect(func():
		var next_bp: Variant = host.art != null and not bool(host.art.blueprint_active)
		host._set_hall_preview(next_bp))
	host.preview_bar.add_child(host.preview_next_btn)
	host._sync_preview_pills()


static func _create_wood_nav_button(host: Control, node_name: String, label_text: String, tip: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.theme_type_variation = "CaptionLabel"
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("ui_custom_feedback", true)
	btn.set_meta("ui_custom_audio", true)
	btn.text = label_text
	btn.tooltip_text = tip
	btn.add_theme_font_size_override("font_size", 12)
	_style_wood_plaque_button(host, btn)
	return btn


static func _style_wood_plaque_button(host: Control, btn: Button, active := false) -> void:
	if btn == host.swap:
		CraftButtons.style_refresh_tag(btn)
		return
	if btn == host.ledger_btn:
		CraftButtons.style_ledger_tag(btn, active)
		return
	if btn == host.back_to_courtyard_btn:
		CraftButtons.style_return_pass(btn)
		return
	if btn == host.preview_next_btn:
		CraftButtons.style_blueprint_tag(btn, active)
		return
	for v in host.room_switch_buttons.values():
		if v == btn:
			CraftButtons.style_room_charm(btn, active)
			return
	CraftButtons.style_eave_tag(btn, active)


static func _build_courtyard_hotspots(host: Control) -> void:
	for entry in [
		["expansion", GameText.camp_ui("camp_management.sync_dock_buttons")],
		["store", GameText.camp_ui("camp_management.sync_dock_buttons_3")],
		["visitors", GameText.camp_ui("camp_management.layout_stage_objects.plaque_text")],
		["neighbors", GameText.camp_ui("camp_management.layout_stage_objects.plaque_text_2")],
		["shop", GameText.camp_ui("camp_management.layout_stage_objects.plaque_text_3")],
	]:
		var key: String = entry[0]
		var btn := Button.new()
		btn.name = "Hotspot_" + key
		btn.accessibility_name = String(entry[1])
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.set_meta("ui_custom_feedback", true)
		btn.set_meta("ui_custom_audio", true)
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
			host._courtyard_expand_dot = _create_vermilion_dot(host, "CourtyardExpandDot")
			tag.add_child(host._courtyard_expand_dot)
			host._courtyard_expand_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._courtyard_expand_dot.offset_left = -8.0
			host._courtyard_expand_dot.offset_top = 2.0
			host._courtyard_expand_dot.offset_right = -2.0
			host._courtyard_expand_dot.offset_bottom = 8.0
		elif key == "store":
			host._courtyard_mithril_dot = _create_azure_dot(host, "CourtyardMithrilDot")
			tag.add_child(host._courtyard_mithril_dot)
			host._courtyard_mithril_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._courtyard_mithril_dot.offset_left = -8.0
			host._courtyard_mithril_dot.offset_top = 2.0
			host._courtyard_mithril_dot.offset_right = -2.0
			host._courtyard_mithril_dot.offset_bottom = 8.0
		elif key == "neighbors":
			host._courtyard_neighbors_dot = _create_amber_dot(host, "CourtyardNeighborsDot")
			tag.add_child(host._courtyard_neighbors_dot)
			host._courtyard_neighbors_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._courtyard_neighbors_dot.offset_left = -8.0
			host._courtyard_neighbors_dot.offset_top = 2.0
			host._courtyard_neighbors_dot.offset_right = -2.0
			host._courtyard_neighbors_dot.offset_bottom = 8.0
		elif key == "shop":
			host._courtyard_shop_dot = _create_amber_dot(host, "CourtyardShopDot")
			tag.add_child(host._courtyard_shop_dot)
			host._courtyard_shop_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			host._courtyard_shop_dot.offset_left = -8.0
			host._courtyard_shop_dot.offset_top = 2.0
			host._courtyard_shop_dot.offset_right = -2.0
			host._courtyard_shop_dot.offset_bottom = 8.0
		btn.mouse_entered.connect(func():
			host.art.hovered_zone = key
			tag.add_theme_color_override("font_color", Color("fae29c"))
			tag.modulate.a = 1.0
			host.sound_requested.emit("ema_hover"))
		btn.mouse_exited.connect(func():
			if host.art.hovered_zone == key:
				host.art.hovered_zone = ""
			tag.add_theme_color_override("font_color", Color("f7ecd4"))
			tag.modulate.a = 0.92)
		btn.pressed.connect(func():
			host.sound_requested.emit("wood")
			host.toggle_drawer(key))
		host.hotspots.add_child(btn)
		host._hotspot_buttons[key] = btn
