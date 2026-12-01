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
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const ProceduralBuildings = preload("res://scripts/views/camp/camp_buildings_procedural.gd")
const StorehouseStage = preload("res://scripts/views/camp/camp_storehouse_stage.gd")
const StorehouseBayContainer = preload("res://scripts/views/camp/storehouse_bay_container.gd")
const TeahouseStage = preload("res://scripts/views/camp/recruit_teahouse_stage.gd")
const RecruitDossier = preload("res://scripts/views/camp/camp_recruit_dossier.gd")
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
	rate.add_child(UI.icon_rect(resource, 14))
	rate.add_child(_hall_income_label(GameText.camp_ui("camp_management_interiors.add_hall_income_rate")))
	return amount


static func _hall_income_label(value: String) -> Label:
	var label := Label.new()
	UI.set_copy(label, value)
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

	host.drawer_title.set_transition(1, 2)
	host.drawer_title.set_ink(ESTATE_IVORY)
	host.drawer_title.set_number_size(23)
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
	UI.set_copy(host.expansion.get_node("CapacityHeading"), GameText.camp_ui("camp_management_interiors.build_main_hall_wood_drawer.text"))
	host.expansion.get_node("CapacityHeading").add_theme_color_override("font_color", UI.SEAL)
	UI.set_copy(host.expansion.get_node("CostHeading"), GameText.camp_ui("camp_management_interiors.build_main_hall_wood_drawer.text_2"))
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
	expedition_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_expedition_edict(expedition_btn)
	UI.button_icon(expedition_btn, "map", 16)
	expedition_btn.pressed.connect(func():
		host.frontier_expedition_requested.emit(host._frontier_region_index))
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
	host.storehouse_stage.empty_clicked.connect(host.close_store_bay_slip)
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

	# Scheduled visiting neighbors patrolling the shelf aisle ABOVE the foreground handcart rail (clear of cart & archway!)
	host.storehouse_neighbors = VenueNeighbors.new()
	host.storehouse_neighbors.name = "StorehouseNeighbors"
	host.storehouse_neighbors.configure_venue("storehouse", [
		{"x_min": 0.21, "x_max": 0.39, "y": 0.762, "speed": 17.0, "phase": 0.5},
		{"x_min": 0.45, "x_max": 0.65, "y": 0.768, "speed": 20.0, "phase": 1.9},
		{"x_min": 0.70, "x_max": 0.88, "y": 0.762, "speed": 16.0, "phase": 3.1},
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

	# Compact diegetic wooden bay action slip (appears beneath clicked stocked bay: 去熔炉 › / 去寄售 › / 去商铺 ›)
	host.store_bay_slip = PanelContainer.new()
	host.store_bay_slip.name = "StoreBayActionSlip"
	host.store_bay_slip.visible = false
	host.store_bay_slip.mouse_filter = Control.MOUSE_FILTER_STOP
	host.store_bay_slip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.store_bay_slip.add_theme_stylebox_override("panel", UI.padded_ornament("3b291cf7", "966e46", 8.0, 4.0, "panel", false, "wood_plaque"))
	var slip_row := HBoxContainer.new()
	slip_row.add_theme_constant_override("separation", 10)
	host.store_bay_slip.add_child(slip_row)
	var make_slip_btn := func(bname: String, txt: String, col: Color) -> Button:
		var b := Button.new()
		b.name = bname
		UI.set_copy(b, txt)
		b.flat = true
		b.theme_type_variation = "CaptionQuietButton"
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.set_meta("ui_custom_audio", true)
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", Color("fae7b4"))
		return b
	host._store_slip_smelt_btn = make_slip_btn.call("BaySmeltBtn", GameText.camp_ui("camp_management_interiors.bay_slip.smelt"), Color("f2ca7e"))
	host._store_slip_smelt_btn.pressed.connect(func():
		var mat := String(host._store_slip_mat)
		host._hide_store_bay_slip()
		host.sound_requested.emit("wood")
		host.forge_smelt_requested.emit(mat if not mat.is_empty() else "iron"))
	slip_row.add_child(host._store_slip_smelt_btn)
	host._store_slip_sell_btn = make_slip_btn.call("BaySellBtn", GameText.camp_ui("camp_management_interiors.bay_slip.sell"), Color("e6d4b3"))
	host._store_slip_sell_btn.pressed.connect(func():
		host._hide_store_bay_slip()
		host.sound_requested.emit("wood")
		host.open_shop_station("sell"))
	slip_row.add_child(host._store_slip_sell_btn)
	host._store_slip_shop_btn = make_slip_btn.call("BayShopBtn", GameText.camp_ui("camp_management_interiors.bay_slip.shop"), Color("f2ca7e"))
	host._store_slip_shop_btn.pressed.connect(func():
		host._hide_store_bay_slip()
		host.sound_requested.emit("wood")
		host.open_shop_station("daily"))
	slip_row.add_child(host._store_slip_shop_btn)
	host._store_slip_forge_btn = make_slip_btn.call("BayForgeBtn", GameText.camp_ui("camp_management_interiors.bay_slip.forge"), Color("9fd8f5"))
	host._store_slip_forge_btn.pressed.connect(func():
		host._hide_store_bay_slip()
		host.sound_requested.emit("wood")
		host.forge_smelt_requested.emit("metal"))
	slip_row.add_child(host._store_slip_forge_btn)
	host.storehouse_view.add_child(host.store_bay_slip)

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
	for kv in [["margin_left", 4], ["margin_right", 2], ["margin_top", 1], ["margin_bottom", 1]]:
		pop_hdr_pad.add_theme_constant_override(String(kv[0]), int(kv[1]))
	pop_col.add_child(pop_hdr_pad)
	var pop_hdr_row := HBoxContainer.new()
	pop_hdr_pad.add_child(pop_hdr_row)
	var pop_title := Label.new()
	UI.set_copy(pop_title, GameText.camp_ui("camp_management_interiors.build_storehouse_interior.pop_title_text"))
	pop_title.theme_type_variation = "SectionLabel"
	pop_title.add_theme_color_override("font_color", WOOD_IVORY)
	pop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_hdr_row.add_child(pop_title)
	var pop_close := Button.new()
	UI.set_copy(pop_close, "×")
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
	UI.set_copy(host.ledger_caravan_link, GameText.camp_ui("camp_management_interiors.build_storehouse_interior.host_ledger_caravan_link_text"))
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

	var bag_link := Button.new()
	bag_link.name = "LedgerBagLink"
	UI.set_copy(bag_link, GameText.camp_ui("camp_management_interiors.ledger.bag_link"))
	bag_link.flat = true
	bag_link.theme_type_variation = "CaptionQuietButton"
	bag_link.focus_mode = Control.FOCUS_NONE
	bag_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bag_link.set_meta("ui_custom_audio", true)
	bag_link.add_theme_color_override("font_color", ESTATE_SAND)
	bag_link.add_theme_color_override("font_hover_color", ESTATE_GOLD)
	bag_link.pressed.connect(func():
		host.sound_requested.emit("paper")
		host.set_ledger_open(false)
		host.bag_requested.emit())
	footer.add_child(bag_link)

	var smelt_link := Button.new()
	smelt_link.name = "LedgerSmeltLink"
	UI.set_copy(smelt_link, GameText.camp_ui("camp_management_interiors.build_storehouse_interior.smelt_link_text"))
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
	host.ledger_popover.minimum_size_changed.connect(host._layout_ledger_popover, CONNECT_DEFERRED)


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

	# Scheduled visiting neighbors seated near the left/right low tea tables & front veranda (clear of candidates!)
	host.teahouse_neighbors = VenueNeighbors.new()
	host.teahouse_neighbors.name = "TeahouseNeighbors"
	host.teahouse_neighbors.configure_venue("teahouse", [
		{"x_min": 0.065, "x_max": 0.155, "y": 0.916, "speed": 12.0, "phase": 0.7},
		{"x_min": 0.38, "x_max": 0.54, "y": 0.954, "speed": 18.0, "phase": 2.1},
		{"x_min": 0.84, "x_max": 0.925, "y": 0.916, "speed": 12.0, "phase": 3.3},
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

	# Quiet post-recruit shortcut slip ("已迎入 X  去居所整备 ›")
	host.post_recruit_bar = PanelContainer.new()
	host.post_recruit_bar.name = "PostRecruitShortcut"
	host.post_recruit_bar.visible = false
	host.post_recruit_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	host.post_recruit_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.post_recruit_bar.add_theme_stylebox_override("panel", UI.padded_ornament("3b291cf2", "966e46", 12.0, 5.0, "panel", false, "wood_plaque"))
	var pr_row := HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 10)
	host.post_recruit_bar.add_child(pr_row)
	host.post_recruit_label = Label.new()
	host.post_recruit_label.theme_type_variation = "CaptionLabel"
	host.post_recruit_label.add_theme_color_override("font_color", Color("f5e5c4"))
	pr_row.add_child(host.post_recruit_label)
	var pr_btn := Button.new()
	pr_btn.name = "PostRecruitInspectBtn"
	UI.set_copy(pr_btn, GameText.camp_ui("camp_management_interiors.post_recruit.inspect"))
	pr_btn.flat = true
	pr_btn.theme_type_variation = "CaptionQuietButton"
	pr_btn.focus_mode = Control.FOCUS_NONE
	pr_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pr_btn.set_meta("ui_custom_audio", true)
	pr_btn.add_theme_color_override("font_color", Color("f2ca7e"))
	pr_btn.add_theme_color_override("font_hover_color", Color("fff2cc"))
	pr_btn.pressed.connect(func():
		var rid := String(host._last_recruited_id)
		host._hide_post_recruit_bar()
		if not rid.is_empty():
			host.sound_requested.emit("wood")
			host.inspect_requested.emit(rid))
	pr_row.add_child(pr_btn)
	host.teahouse_view.add_child(host.post_recruit_bar)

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
	host.neighbors_panel.keepsake_toggle_requested.connect(func(ks_id: String):
		host.keepsake_toggle_requested.emit(ks_id))
	host.neighbors_panel.codex_jump_requested.connect(func(npc_id: String):
		host.npc_codex_requested.emit(npc_id))
	host.neighbors_panel.sound_requested.connect(func(kind: String):
		host.sound_requested.emit(kind))
	host.add_child(host.neighbors_panel)

	host.courtyard_neighbors = CourtyardNeighbors.new()
	host.courtyard_neighbors.name = "CourtyardNeighbors"
	host.courtyard_neighbors.npc_interact_requested.connect(func(npc_id: String, verb: String):
		if verb == "date_open":
			host.sound_requested.emit("paper")
			host.open_date_for(npc_id)
			return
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
	var panel: Control = (load("res://scenes/ui/pages/shop_page.tscn") as PackedScene).instantiate()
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

	var left_rail := _add_room_rail(host.room_top_bar, "CourtyardRail")
	host.back_to_courtyard_btn = _create_room_plaque(host, "BackToCourtyard", "camp/room_courtyard",
		GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_back_to_courtyard_btn"),
		GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_back_to_courtyard_btn_2"))
	host.back_to_courtyard_btn.pressed.connect(func():
		host.sound_requested.emit("wood")
		host.open_drawer(""))
	left_rail.add_child(host.back_to_courtyard_btn)

	host.ledger_btn = _create_room_plaque(host, "LedgerButton", "camp/room_ledger",
		GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_ledger_btn"),
		GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_ledger_btn_2"))
	host.ledger_btn.hide()
	host.ledger_btn.pressed.connect(func():
		host.set_ledger_open(not host.ledger_open))
	left_rail.add_child(host.ledger_btn)
	host.ledger_btn.item_rect_changed.connect(host._layout_ledger_popover)

	host.roster_cap_plaque = _create_room_plaque(host, "RosterCapPlaque", "camp/room_capacity", "", GameText.camp_ui("camp_management_interiors.room_plaque.capacity"))
	host.roster_cap_plaque.hide()
	host.roster_cap_plaque.pressed.connect(func():
		if host._roster_full:
			host.sound_requested.emit("wood")
			host.open_drawer("expansion"))
	left_rail.add_child(host.roster_cap_plaque)

	host.swap.reparent(left_rail, false)
	host.swap.hide()
	host.swap.focus_mode = Control.FOCUS_ALL
	host.swap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.swap.set_meta("ui_custom_feedback", true)
	host.swap.set_meta("ui_custom_audio", true)
	_style_room_plaque(host.swap, "camp/room_refresh")
	var swap_label := GameText.camp_ui("camp_lobby_presenter.present.host_swap_text")
	host.swap.accessibility_name = swap_label
	UI.set_copy(host.swap, swap_label)
	host.swap_caption = _attach_room_plaque_caption(host.swap, host.motion_enabled)
	host.swap.pressed.connect(func():
		host.sound_requested.emit("paper")
		if host.teahouse_stage != null:
			host.teahouse_stage.play_refresh_sway())

	host.invite_tea_btn = _create_room_plaque(host, "RecruitInviteButton", "camp/room_invite",
		GameText.camp_ui("camp_management_interiors.build_room_top_bar.host_invite_tea_btn_text"), "")
	host.invite_tea_btn.hide()
	host.invite_tea_btn.pressed.connect(func():
		host.sound_requested.emit("seal")
		if host.teahouse_stage != null:
			host.teahouse_stage.play_refresh_sway()
		host.bag_item_use_requested.emit("recruit_invite"))
	left_rail.add_child(host.invite_tea_btn)
	host.invite_caption = _attach_room_plaque_caption(host.invite_tea_btn, host.motion_enabled)

	host.recruit_pref_btn = _create_room_plaque(host, "RecruitPrefButton", "camp/room_pref",
		GameText.camp_ui("camp_management_interiors.recruit_pref.any"),
		GameText.camp_ui("camp_management_interiors.recruit_pref.access"))
	host.recruit_pref_btn.hide()
	host.recruit_pref_btn.pressed.connect(func():
		host.sound_requested.emit("wood")
		host.cycle_recruit_preference())
	left_rail.add_child(host.recruit_pref_btn)
	host.recruit_pref_caption = _attach_room_plaque_caption(host.recruit_pref_btn, host.motion_enabled)

	host.neighbor_attention_btn = _create_room_plaque(host, "NeighborAttentionButton", "camp/room_visit",
		GameText.camp_ui("camp_management_interiors.neighbor_attention.label"),
		GameText.camp_ui("camp_management_interiors.neighbor_attention.access"))
	host.neighbor_attention_btn.hide()
	host.neighbor_attention_btn.pressed.connect(func():
		if host.neighbors_panel != null:
			host.neighbors_panel.jump_next_attention())
	left_rail.add_child(host.neighbor_attention_btn)
	host.neighbor_attention_caption = _attach_room_plaque_caption(host.neighbor_attention_btn, host.motion_enabled)

	var left_spacer := Control.new()
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.room_top_bar.add_child(left_spacer)

	# Centered Storehouse material focus & smelter shortcut strip (visible only when a raw material bay is clicked in Storehouse)
	host.store_focus_bar = PanelContainer.new()
	host.store_focus_bar.name = "StoreFocusBar"
	host.store_focus_bar.visible = false
	host.store_focus_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.store_focus_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.store_focus_bar.add_theme_stylebox_override("panel", UI.padded_ornament("3b291cf0", "966e46", 10.0, 4.0, "panel", false, "wood_plaque"))
	var sf_row := HBoxContainer.new()
	sf_row.name = "Row"
	sf_row.add_theme_constant_override("separation", 8)
	host.store_focus_bar.add_child(sf_row)
	var sf_icon := UI.icon_rect("iron", 16, &"dark_color")
	sf_icon.name = "Icon"
	sf_row.add_child(sf_icon)
	var sf_info := Label.new()
	sf_info.name = "Info"
	sf_info.theme_type_variation = "CaptionLabel"
	sf_info.add_theme_font_size_override("font_size", 11)
	sf_info.add_theme_color_override("font_color", WOOD_IVORY)
	sf_row.add_child(sf_info)
	var sf_sources := Label.new()
	sf_sources.name = "Sources"
	sf_sources.theme_type_variation = "CaptionLabel"
	sf_sources.add_theme_font_size_override("font_size", 11)
	sf_sources.add_theme_color_override("font_color", Color("d6c19e"))
	sf_row.add_child(sf_sources)
	var sf_smelt := Button.new()
	sf_smelt.name = "SmeltBtn"
	UI.set_copy(sf_smelt, GameText.camp_ui("camp_storehouse.focus_bar.smelt_cta"))
	sf_smelt.focus_mode = Control.FOCUS_NONE
	sf_smelt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sf_smelt.set_meta("ui_custom_audio", true)
	sf_smelt.theme_type_variation = "CaptionLabel"
	sf_smelt.add_theme_font_size_override("font_size", 11)
	sf_smelt.add_theme_color_override("font_color", Color("fae294"))
	sf_smelt.add_theme_color_override("font_hover_color", Color("fff7e0"))
	sf_smelt.add_theme_stylebox_override("normal", UI.padded_ornament("5c3a21e8", "c99448", 8.0, 2.0, "panel", false, "wood_plaque"))
	sf_smelt.add_theme_stylebox_override("hover", UI.padded_ornament("754b2af5", "f0c869", 8.0, 2.0, "panel", false, "wood_plaque"))
	sf_smelt.add_theme_stylebox_override("pressed", UI.padded_ornament("422917f5", "b08354", 8.0, 2.0, "panel", false, "wood_plaque"))
	sf_smelt.pressed.connect(func():
		host.sound_requested.emit("wood")
		var mat_id := String(host._focused_smelt_mat)
		if not mat_id.is_empty():
			host.forge_smelt_requested.emit(mat_id))
	sf_row.add_child(sf_smelt)
	var sf_close := Button.new()
	sf_close.name = "CloseBtn"
	UI.set_copy(sf_close, "×")
	sf_close.flat = true
	sf_close.focus_mode = Control.FOCUS_NONE
	sf_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sf_close.set_meta("ui_custom_audio", true)
	sf_close.add_theme_color_override("font_color", Color("c4b293"))
	sf_close.add_theme_color_override("font_hover_color", WOOD_IVORY)
	sf_close.pressed.connect(func():
		host.sound_requested.emit("paper")
		host._focused_smelt_mat = ""
		CampManagementPresenter.refresh_store_focus_bar(host, ""))
	sf_row.add_child(sf_close)
	host.room_top_bar.add_child(host.store_focus_bar)

	# Centered Teahouse candidate filter strip (All / New Material / Missing Job)
	host.teahouse_filter_bar = HBoxContainer.new()
	host.teahouse_filter_bar.name = "TeahouseFilterBar"
	host.teahouse_filter_bar.visible = false
	host.teahouse_filter_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.teahouse_filter_bar.add_theme_constant_override("separation", 6)
	host.room_top_bar.add_child(host.teahouse_filter_bar)

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.room_top_bar.add_child(right_spacer)

	host.room_switcher = _add_room_rail(host.room_top_bar, "RoomSwitcher")
	for spec in [
		["store", "camp/room_store", Glossary.camp_hall_name("store")],
		["expansion", "camp/room_hall", Glossary.camp_hall_name("expansion")],
		["visitors", "camp/room_recruit", Glossary.camp_hall_name("visitors")],
		["neighbors", "camp/room_tea", Glossary.camp_hall_name("neighbors")],
		["shop", "camp/room_shop", Glossary.page_name("shop")],
	]:
		var key: String = spec[0]
		var btn := _create_room_plaque(host, "RoomSwitch_" + key, spec[1], spec[2], spec[2])
		btn.toggle_mode = true
		btn.mouse_entered.connect(func():
			if host.active_drawer != key:
				host.sound_requested.emit("ema_hover"))
		btn.pressed.connect(func():
			host.sound_requested.emit("wood")
			host.toggle_drawer(key))
		host.room_switcher.add_child(btn)
		host.room_switch_buttons[key] = btn

static func _add_room_rail(parent: Control, node_name: String) -> HBoxContainer:
	var rail := HBoxContainer.new()
	rail.name = node_name
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rail.add_theme_constant_override("separation", 7)
	rail.draw.connect(func(): CraftButtons.draw_eave_rail(rail))
	parent.add_child(rail)
	return rail


static func _create_room_plaque(host: Control, node_name: String, icon_id: String,
		label: String, accessible_label: String) -> Button:
	var button := _create_wood_nav_button(host, node_name, label, accessible_label)
	_style_room_plaque(button, icon_id)
	return button


static func _style_room_plaque(button: Button, icon_id: String) -> void:
	button.custom_minimum_size = Vector2(54, 51)
	CraftButtons.style_room_charm(button, false)
	UI.button_icon(button, icon_id, 20, &"light")


static func _attach_room_plaque_caption(button: Button, motion_enabled: bool) -> Control:
	var caption := preload("res://scripts/views/camp/camp_room_plaque_caption.gd").new()
	caption.motion_enabled = motion_enabled
	button.add_child(caption)
	return caption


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
	host.hall_tier_bar = HBoxContainer.new()
	host.hall_tier_bar.name = "HallTierBar"
	host.hall_tier_bar.add_theme_constant_override("separation", 5)
	host.hall_tier_bar.visible = false
	host.add_child(host.hall_tier_bar)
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
	btn.accessibility_name = tip if not tip.is_empty() else label_text
	UI.set_copy(btn, label_text)
	btn.add_theme_font_size_override("font_size", 12)
	_style_wood_plaque_button(host, btn)
	return btn


static func _style_wood_plaque_button(host: Control, btn: Button, active := false) -> void:
	if btn in [host.swap, host.ledger_btn, host.back_to_courtyard_btn, host.roster_cap_plaque, host.invite_tea_btn]:
		CraftButtons.style_room_charm(btn, active)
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
		UI.set_copy(tag, entry[1])
		tag.theme_type_variation = "CaptionLabel"
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_color_override("font_color", Color("f7ecd4"))
		tag.add_theme_stylebox_override("normal", UI.padded_ornament("422e1ff2", "8c6645", 10.0, 3.0, "panel", false, "wood_plaque"))
		tag.modulate.a = 0.94
		btn.add_child(tag)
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
