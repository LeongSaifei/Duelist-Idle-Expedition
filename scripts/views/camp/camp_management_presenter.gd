class_name CampManagementPresenter
extends RefCounted
## Snapshot presentation logic for CampManagement: expansion costs/capacity/results, storehouse cargo bays, bay plaques, courtyard tooltips, and ledger popover.
## Stateless static presenter operating on host: Control (zero RefCounted back-references).

const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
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

static func _upgrade_benefits(host: Control, snapshot: Dictionary) -> PackedStringArray:
	var camp: Dictionary = snapshot.camp
	var parts := PackedStringArray()
	if int(camp.get("next_level_cap", snapshot.level_cap)) > int(snapshot.level_cap):
		parts.append(GameText.camp_ui("camp_management_presenter.upgrade_benefits") % [snapshot.level_cap, camp.next_level_cap])
	for entry in [[GameText.camp_ui("camp_management_presenter.upgrade_benefits_2"), "party_limit", Data.party_cap(int(camp.level) + 1)], [GameText.camp_ui("camp_management_presenter.upgrade_benefits_3"), "roster_limit", Data.roster_cap(int(camp.level) + 1)], [GameText.camp_ui("camp_management_presenter.upgrade_benefits_4"), "job_limit", Data.job_cap(int(camp.level) + 1)]]:
		if int(entry[2]) > int(snapshot.get(entry[1], entry[2])):
			parts.append("%s %d→%d" % [entry[0], snapshot[entry[1]], entry[2]])
	for entry in [[GameText.camp_ui("almanac_chrome.blessing_text"), "gold_per_tick", "next_gold_per_tick"], [GameText.camp_ui("camp_recruit_dossier.present_candidate.mat_name"), "wood_per_tick", "next_wood_per_tick"]]:
		var current := int(camp.get(entry[1], 0))
		var after := int(camp.get(entry[2], current))
		if after > current:
			parts.append(GameText.camp_ui("camp_management_presenter.upgrade_benefits_5") % [entry[0], roundi(current * 3600.0 / float(camp.period)), roundi(after * 3600.0 / float(camp.period))])
	return parts


static func _present_costs(host: Control, snapshot: Dictionary, capped: bool) -> void:
	var camp: Dictionary = snapshot.camp
	var costs: HFlowContainer = host.expansion.get_node("Costs")
	costs.visible = not capped
	var signature := JSON.stringify([camp.upgrade, snapshot.get("gold", 0), snapshot.get("wood", 0), snapshot.get("iron", 0)])
	if signature != host.cost_signature:
		host.cost_signature = signature
		for key in ["gold", "wood", "iron"]:
			var amount := int(camp.upgrade.get(key, 0))
			var stock := int(snapshot.get(key, 0))
			var chip: HBoxContainer = costs.get_node_or_null(key)
			if amount <= 0:
				if chip != null:
					chip.hide()
				continue
			if chip == null:
				chip = host._resource("coin" if key == "gold" else key, "", "", true)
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
						var cr := Rect2(Vector2(-5.0, -2.0), chip.size + Vector2(10.0, 4.0))
						chip.draw_rect(cr, Color(0.76, 0.58, 0.32, 0.16))
						chip.draw_rect(Rect2(cr.position.x + 2.0, cr.end.y - 1.5, maxf(0.0, cr.size.x - 4.0), 1.5), Color(0.72, 0.52, 0.28, 0.72)))
				chip.gui_input.connect(func(event: InputEvent):
					if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
						host._jump_to_storehouse_bay(target_key))
				host._focusable(chip, ESTATE_GOLD)
				costs.add_child(chip)
			chip.show()
			var label: Label = chip.get_child(1)
			label.text = host._number(amount)
			var gap := maxi(0, amount - stock)
			label.add_theme_color_override("font_color", ESTATE_ALERT if gap > 0 else ESTATE_IVORY)
			ResourceTooltip.assign(chip, GameText.tooltips("camp_management_presenter.present_costs.chip", true) % [host._number(gap), CopyFormat.resource_icon(key)] if gap > 0 else "")

	var reason: RichTextLabel = host.expansion.get_node("CampReason")
	var action: Dictionary = camp.action
	var has_shortage := false
	for key in ["gold", "wood", "iron"]:
		if int(camp.upgrade.get(key, 0)) > int(snapshot.get(key, 0)):
			has_shortage = true
			break
	reason.visible = not capped and not bool(action.get("ok", false)) and not has_shortage
	var reason_text := str(action.get("reason", "")) if reason.visible else ""
	reason.set_description(reason_text)
	reason.tooltip_text = reason_text


static func _present_capacity(host: Control, snapshot: Dictionary, capped := false) -> void:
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
		"Party": "%d→%d" % [snapshot.party_limit, next_party] if rising.Party else "%d" % snapshot.party_limit,
		"Roster": "%d→%d" % [snapshot.roster_limit, next_roster] if rising.Roster else "%d" % snapshot.roster_limit,
		"Jobs": "%d→%d" % [snapshot.job_limit, next_job] if rising.Jobs else "%d" % snapshot.job_limit,
	}
	host.training_badge.set_level(int(snapshot.level_cap), "→%d" % next_cap if rising.Training else "")
	for key in capacity:
		host.capacity_grid.get_node(key + "/Body/Value").text = capacity[key]
	host.capacity_grid.get_node("Training/Body/Value").add_theme_color_override("font_color", ESTATE_GOLD if rising.Training else ESTATE_IVORY)
	var limits := {
		"Party": [snapshot.party.size(), snapshot.party_limit, "party_next_camp"],
		"Roster": [snapshot.roster_count, snapshot.roster_limit, "roster_next_camp"],
		"Jobs": [snapshot.get("job_count", 0), snapshot.job_limit, "job_next_camp"],
	}
	for key in limits:
		var entry: Array = limits[key]
		var full := int(entry[0]) >= int(entry[1])
		var tile: Control = host.capacity_grid.get_node(key)
		var caption: Label = tile.get_node("Body/Caption")
		var title := caption.text
		var val_col: Color = ESTATE_GOLD if bool(rising[key]) else ESTATE_IVORY
		tile.get_node("Body/Value").add_theme_color_override("font_color", val_col)
		var capacity_hint := GameText.tooltips("camp.capacity.full") if full else GameText.tooltips("detail.two_lines")
		tile.tooltip_text = capacity_hint % [title, host._next(int(snapshot.get(entry[2], -1)))]
		if key == "Party":
			tile.tooltip_text += CopyCatalog.CAMP["party_cap_tip_fmt"] % [snapshot.get("party_cost", 0), snapshot.get("party_budget", 0)]
		elif key == "Roster":
			var v_cnt: int = snapshot.get("lobby", []).size() if snapshot.has("lobby") else host._visitor_count
			host._roster_can_recruit = (not full) and v_cnt > 0
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if host._roster_can_recruit else Control.CURSOR_ARROW
			tile.focus_mode = Control.FOCUS_ALL if host._roster_can_recruit else Control.FOCUS_NONE
			if host._roster_can_recruit:
				tile.tooltip_text += GameText.tooltips("camp_management_presenter.present_capacity")
	host.capacity_grid.get_node("Training").tooltip_text = CopyCatalog.CAMP["level_cap_tip_fmt"] % snapshot.level_cap

static func _present_visitors_status(host: Control, snapshot: Dictionary) -> void:
	var count := int(snapshot.get("roster_count", 0))
	var limit := int(snapshot.get("roster_limit", 4))
	var full := count >= limit
	host._roster_full = full
	var next_level := int(snapshot.get("roster_next_camp", -1))
	if host.roster_cap_label != null:
		host.roster_cap_label.text = "%d/%d" % [count, limit]
		host.roster_cap_label.add_theme_color_override("font_color", Color("f4b094") if full else WOOD_IVORY)
	if host.roster_cap_arrow != null:
		host.roster_cap_arrow.visible = full
	if host.roster_cap_plaque != null:
		host.roster_cap_plaque.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if full else Control.CURSOR_ARROW
		var tip := GameText.camp_ui("camp_management_presenter.present_visitors_status.tip") % [count, limit]
		if full:
			tip += GameText.camp_ui("camp_management_presenter.present_visitors_status") + (GameText.camp_ui("camp_management_presenter.present_visitors_status_2") % next_level if next_level > 0 else GameText.camp_ui("camp_management.next_2")) + "）"
		else:
			tip += GameText.camp_ui("camp_management_presenter.present_visitors_status_3") % (limit - count)
		host.roster_cap_plaque.tooltip_text = tip
	# Keep hidden backing label synced cleanly for any tooling/inspection
	var parts := PackedStringArray()
	if full:
		parts.append(GameText.camp_ui("camp_management_presenter.present_visitors_status_4") % [count, limit])
		parts.append(GameText.camp_ui("camp_management_presenter.present_visitors_status_2") % next_level if next_level > 0 else GameText.camp_ui("camp_management.next_2"))
	host.visitor_status.text = CopyFormat.join_meta(parts)
	host.visitor_status.tooltip_text = host.roster_cap_plaque.tooltip_text if host.roster_cap_plaque != null else host.visitor_status.text


static func _present_result(host: Control, snapshot: Dictionary) -> void:
	if host._last_snapshot.is_empty():
		return
	var previous := int(host._last_snapshot.camp.level)
	var level := int(snapshot.camp.level)
	if level < previous or snapshot.get("run_seed", 0) != host._last_snapshot.get("run_seed", 0):
		host.result_label.hide()
		host.result_timer.stop()
		return
	if level != previous + 1 or not host.is_visible_in_tree():
		return
	host.sound_requested.emit("level_up")
	# Auto-exit blueprint view on expansion so the player immediately sees the live carpentry celebration on the real hall!
	if host.art != null and bool(host.art.blueprint_active):
		host.art.blueprint_active = false
		host.art.set_preview_level(0)
		host._sync_preview_pills()
	host.art.trigger_upgrade_celebration()
	host._layout_stage_objects.call_deferred()
	if host.motion_enabled and host.is_visible_in_tree():
		host._scroll_stamp_alpha = 1.0
		if is_instance_valid(host._scroll_stamp_overlay):
			host._scroll_stamp_overlay.queue_redraw()
			var st_tw := TweenSlots.restart_tween(host, &"expansion_stamp")
			st_tw.tween_method(func(v: float):
				host._scroll_stamp_alpha = v
				if is_instance_valid(host._scroll_stamp_overlay):
					host._scroll_stamp_overlay.queue_redraw(), 1.0, 0.0, 1.45).set_delay(0.45)
		for entry in [["Training", "level_cap"], ["Party", "party_limit"], ["Roster", "roster_limit"], ["Jobs", "job_limit"]]:
			if int(snapshot.get(entry[1], 0)) <= int(host._last_snapshot.get(entry[1], 0)):
				continue
			var tile: Control = host.capacity_grid.get_node(entry[0])
			tile.self_modulate = Color("ffe4a8")
			var tween := TweenSlots.restart_tween(tile, &"capacity_flash")
			tween.tween_property(tile, "self_modulate", Color.WHITE, 0.45)
			host._capacity_tweens.append(tween)
	host._capacity_tweens = host._capacity_tweens.filter(func(tween): return tween.is_running())



static func present_materials(host: Control, snapshot: Dictionary) -> void:
	if host.storehouse_stage != null:
		host.storehouse_stage.present(snapshot)

	# 1. Update matching Gold Coffer wooden tally plaque
	var camp: Dictionary = snapshot.get("camp", {})
	var gold_stock := int(snapshot.get("gold", 0))
	var gold_tick := int(camp.get("gold_per_tick", 0))
	var period := maxi(1, int(camp.get("period", 30)))
	if host.gold_plaque != null:
		host.gold_plaque.get_node("Body/Heading/Amount").text = ResourceText.compact_amount(gold_stock)
		var g_rate: Label = host.gold_plaque.get_node("Body/Rate")
		g_rate.text = GameText.camp_ui("camp_management_presenter.present_materials.g_rate_text") % [gold_tick, period]
		var gold_tip := CopyCatalog.camp_tooltip("gold_plaque_tip_fmt") % [host._number(gold_stock), period, gold_tick, CopyFormat.duration_words(Data.OFFLINE_CAP_SECONDS)]
		ResourceTooltip.assign(host.gold_plaque, gold_tip)
		if host.storehouse_stage != null:
			host.storehouse_stage.set_bay_tooltip("gold", gold_tip)
		_style_bay_plaque(host, host.gold_plaque, false)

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
				"note": String(spec.get("note", CopyCatalog.CAMP["material_locked_short"])),
			})
	entries.append({"id": "metal", "name": UI.Resources.display_name("metals"), "amount": snapshot.get("metals", 0), "income": 0, "period": Data.METAL_PERIOD, "remaining": ceili(float(snapshot.get("metal_remaining", 0)) / 60.0), "cap": snapshot.get("metal_cap", 3)})
	var signature := JSON.stringify(entries)
	if signature == host.material_signature:
		return
	host.material_signature = signature
	var ids := PackedStringArray()
	for entry in entries:
		var id := str(entry.id)
		ids.append(id)
		var tile: PanelContainer = host.materials.get_node_or_null(id)
		if tile == null:
			tile = _create_bay_plaque(host, id, str(entry.name))
			host.materials.add_child(tile)
		host.materials.move_child(tile, ids.size() - 1)
		var amount_val := int(entry.amount)
		var income_val := int(entry.income)
		var inactive := id != "metal" and id != "wood" and income_val <= 0 and amount_val <= 0
		var amount: Label = tile.get_node("Body/Heading/Amount")
		amount.text = ResourceText.compact_amount(amount_val) + " / %d" % int(entry.cap) if id == "metal" else ResourceText.compact_amount(amount_val)
		var rate: Label = tile.get_node("Body/Rate")
		if id == "metal":
			rate.text = GameText.camp_ui("camp_management_presenter.present_materials.rate_text") if amount_val >= int(entry.cap) else GameText.camp_ui("camp_management_presenter.present_materials") % (float(entry.remaining) / 60.0) if int(entry.remaining) >= 60 else GameText.camp_ui("camp_management_presenter.present_materials_2") % int(entry.remaining)
		else:
			rate.text = GameText.camp_ui("camp_management_presenter.present_materials.g_rate_text") % [income_val, int(entry.period)] if income_val > 0 else "—"
			rate.tooltip_text = CopyCatalog.CAMP["material_locked_tip"] if income_val <= 0 else rate.text
			rate.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_bay_plaque(host, tile, inactive)
		if id == "metal" and amount_val >= int(entry.cap):
			rate.add_theme_color_override("font_color", Color("9fd8f5"))
		var note := GameText.camp_ui("camp_management_presenter.present_materials.note") % [CopyFormat.duration_words(Data.METAL_PERIOD), int(snapshot.get("metal_cap", Data.METAL_CAP))] if id == "metal" else str(entry.get("note", ""))
		var material_tip := GameText.tooltips("camp_management_presenter.present_materials.tile", true) % [CopyFormat.resource_icon("metals" if id == "metal" else id), host._number(amount_val), rate.text, note]
		if inactive:
			material_tip += GameText.tooltips("camp_management_presenter.present_materials")
		ResourceTooltip.assign(tile, material_tip)
		if host.storehouse_stage != null:
			host.storehouse_stage.set_bay_tooltip(id, material_tip)
	for tile in host.materials.get_children():
		if not ids.has(str(tile.name)):
			host.materials.remove_child(tile)
			tile.queue_free()
	if host.storehouse_stage != null:
		_sync_storehouse_bay_hover(host, host.storehouse_stage.focused_id)
	host._mithril_full = int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 3)))
	host._sync_dock_buttons()
	host._layout_storehouse_overlays.call_deferred()


static func _sync_storehouse_bay_hover(host: Control, focused: String) -> void:
	if host.gold_plaque != null:
		var g_hov := focused == "gold"
		host.gold_plaque.set_meta("hovered", g_hov)
		host.gold_plaque.add_theme_stylebox_override("panel", UI.padded_ornament("573e2af6" if g_hov else "463121f2", "b08354" if g_hov else "966e46", 9.0, 4.0, "panel", false, "wood_plaque"))
		host.gold_plaque.queue_redraw()
	if host.materials == null:
		return
	for tile in host.materials.get_children():
		if not (tile is PanelContainer):
			continue
		var is_hov: bool = String(tile.name) == focused
		tile.set_meta("hovered", is_hov)
		if bool(tile.get_meta("dim_inactive", false)):
			var rate: Label = tile.get_node_or_null("Body/Rate")
			if rate != null:
				rate.text = GameText.camp_ui("camp_management_presenter.sync_storehouse_bay_hover.rate_text") if is_hov else "—"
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


static func _create_bay_plaque(host: Control, id: String, title: String) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = id
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host._focusable(tile, Color("f0c869"))
	tile.mouse_entered.connect(func():
		if host.storehouse_stage != null:
			host.storehouse_stage.set_focused_resource(id))
	tile.focus_entered.connect(func():
		if host.storehouse_stage != null:
			host.storehouse_stage.set_focused_resource(id))
	tile.mouse_exited.connect(func():
		if host.storehouse_stage != null and host.storehouse_stage.focused_id == id:
			host.storehouse_stage.set_focused_resource(""))
	tile.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			host._on_shelf_selected(id))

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

	var icon := UI.icon_rect(id, 16, &"dark_color")
	icon.name = "Icon"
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
	_style_bay_plaque(host, tile, false)
	return tile


static func _style_bay_plaque(host: Control, tile: PanelContainer, dim_inactive: bool) -> void:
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


static func _refresh_ledger_popover(host: Control) -> void:
	if host.ledger_entries_box == null or host.ledger_summary_label == null:
		return
	for child in host.ledger_entries_box.get_children():
		host.ledger_entries_box.remove_child(child)
		child.queue_free()

	var camp: Dictionary = host._full_snapshot.get("camp", {})
	var period := maxi(1, int(camp.get("period", 30)))
	var gold_hr := roundi(float(camp.get("gold_per_tick", 0)) * 3600.0 / float(period))
	var wood_hr := roundi(float(camp.get("wood_per_tick", 0)) * 3600.0 / float(period))
	var secs := maxi(0, int(host._offline_reward.get("seconds", 0)))
	var items: Array = []
	if secs >= 5:
		if int(host._offline_reward.get("gold", 0)) > 0:
			items.append(["coin", GameText.camp_ui("almanac_chrome.blessing_text"), "+%s" % host._number(int(host._offline_reward.gold))])
		if int(host._offline_reward.get("wood", 0)) > 0:
			items.append(["wood", GameText.camp_ui("camp_recruit_dossier.present_candidate.mat_name"), "+%s" % host._number(int(host._offline_reward.wood))])
		for raw in host._offline_reward.get("materials", []):
			var text := str(raw).strip_edges()
			var parts := text.split("+")
			if parts.size() >= 2:
				var m_name := parts[0].strip_edges()
				var m_key: Variant = ResourceText.NAMES.find_key(m_name)
				items.append([UI.resource_symbol(str(m_key)) if m_key != null else "reward", m_name, "+" + parts[1].strip_edges()])
		if int(host._offline_reward.get("metals", 0)) > 0:
			items.append(["metal", GameText.camp_ui("almanac_chrome.blessing_text_2"), "+%d" % int(host._offline_reward.metals)])
	if secs >= 5 and not items.is_empty():
		var hrs := secs / 3600
		var mins := (secs % 3600) / 60
		var dur := GameText.camp_ui("camp_management_presenter.refresh_ledger_popover.dur") % [hrs, mins] if hrs > 0 else GameText.camp_ui("camp_management_presenter.refresh_ledger_popover.dur_2") % [mins, secs % 60]
		host.ledger_summary_label.text = GameText.camp_ui("camp_management_presenter.refresh_ledger_popover.host_ledger_summary_label_text") % dur
		for it in items:
			host.ledger_entries_box.add_child(_ledger_row(host, it[0], it[1], it[2]))
	else:
		host.ledger_summary_label.text = GameText.camp_ui("camp_management_presenter.refresh_ledger_popover.host_ledger_summary_label_text_2")
		host.ledger_entries_box.add_child(_ledger_row(host, "coin", GameText.camp_ui("camp_management_presenter.refresh_ledger_popover"), GameText.camp_ui("camp_management_presenter.refresh_ledger_popover_2") % host._number(gold_hr)))
		host.ledger_entries_box.add_child(_ledger_row(host, "wood", GameText.camp_ui("camp_management_presenter.refresh_ledger_popover_3"), GameText.camp_ui("camp_management_presenter.refresh_ledger_popover_2") % host._number(wood_hr)))
		for row in host._full_snapshot.get("material_rows", []):
			if int(row.get("income", 0)) > 0 and str(row.get("id", "")) != "wood":
				host.ledger_entries_box.add_child(_ledger_row(host, UI.resource_symbol(str(row.id)), str(row.name), GameText.camp_ui("camp_management_presenter.present_materials.g_rate_text") % [int(row.income), int(row.period)]))

	var hub: Dictionary = host._full_snapshot.get("camp_hub", {})
	host.ledger_caravan_link.visible = bool(hub.get("caravan_active", false))


static func _ledger_row(host: Control, icon_key: String, title: String, value: String) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.add_theme_stylebox_override("panel", UI.padded_ornament("e7dbc3", "966e46", 9.0, 4.0, "panel", false, "bamboo_slot"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	slot.add_child(row)
	row.add_child(UI.icon_rect(icon_key, 16))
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


static func present_courtyard_visitors(host: Control, rows: Array) -> void:
	host._visitor_count = rows.size()
	host.visitors_tab.visible = true
	if host.swap != null:
		host.swap.visible = host.active_drawer == "visitors" and host._visitor_count > 0
	if host.invite_tea_btn != null:
		host.invite_tea_btn.visible = host.active_drawer == "visitors" and host._visitor_count > 0 and host._recruit_invite_qty > 0
	host._sync_dock_buttons()
	var visuals := PackedStringArray()
	for entry in rows:
		var visual := str(entry.get("hero", {}).get("visual_id", ""))
		if not visual.is_empty():
			visuals.append(visual)
		if visuals.size() >= 3:
			break
	var sig := ",".join(visuals)
	if sig == host.visitor_stage_signature:
		host._layout_stage_objects()
		return
	host.visitor_stage_signature = sig
	for child in host.courtyard_visitors.get_children():
		host.courtyard_visitors.remove_child(child)
		child.queue_free()
	if host.character_library == null:
		host._layout_stage_objects()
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
		host.courtyard_visitors.add_child(holder)
		sprite.set_visual(host.character_library, visual_id)
		sprite.set_motion_enabled(host.motion_enabled)
		sprite.actor.flip_h = true
	host._layout_stage_objects()
