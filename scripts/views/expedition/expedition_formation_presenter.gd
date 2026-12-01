extends RefCounted
const TeamStatus = preload("res://scripts/contracts/expedition_team_status.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Builds team controls and projects the selected team into its formation panel.


const Specs = preload("res://scripts/views/expedition/expedition_page_specs.gd")
const Data=preload("res://scripts/models/game_data.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const UI=preload("res://scripts/views/shared/ui_theme.gd")
const UIIcons = preload("res://scripts/views/shared/ui_icons.gd")
const HoverPlacement = preload("res://scripts/views/shared/hover_placement.gd")
const PILL_BUTTON_SIZE := Vector2(56, 46)
const PILL_ICON_SIZE := 24
const WASHI_TEX = preload("res://assets/ui/textures/washi_paper.png")
static var SLOT_ROLES := Specs.SLOT_ROLES
const DeploymentCard = preload("res://scripts/views/expedition/expedition_formation_card.gd").DeploymentCard


static func _build_team_picker(host: Control) -> void:
	host.team_picker_pill = PanelContainer.new()
	host.team_picker_pill.name = "TeamPickerPill"
	host.team_picker_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	host.team_picker_pill.size_flags_vertical = Control.SIZE_SHRINK_END
	var pill_box := UI.flat_box({
		"bg_color": Color("f6efe0", 0.94),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 7,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.12, 0.08, 0.05, 0.20),
		"content_margin_left": 3.0,
		"content_margin_right": 3.0,
		"content_margin_top": 2.0,
		"content_margin_bottom": 2.0,
	})
	host.team_picker_pill.add_theme_stylebox_override("panel", pill_box)
	host.team_picker_pill.draw.connect(func():
		var ps  = host.team_picker_pill.size
		if ps.x < 16.0 or ps.y < 16.0:
			return
		var t  = host._active_ui_theme()
		host.team_picker_pill.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(t.washi_tint))
		host.team_picker_pill.draw_rect(Rect2(3.0, 0.0, ps.x - 6.0, 1.0), Color(t.top_hi))
		host.team_picker_pill.draw_rect(Rect2(2.0, ps.y - 2.0, ps.x - 4.0, 2.0), Color(t.bottom_shade)))
	var start_idx  = host.start_button.get_index()
	host.preparation_row.add_child(host.team_picker_pill)
	host.preparation_row.move_child(host.team_picker_pill, start_idx)
	host.team_picker = HBoxContainer.new()
	host.team_picker.name = "TeamPicker"
	host.team_picker.add_theme_constant_override("separation", 3)
	host.team_picker_pill.add_child(host.team_picker)
	var group  := ButtonGroup.new()
	host._team_icon_rects.clear()
	host._team_overlay_nodes.clear()
	host._team_captions.clear()
	for i in Data.EXPEDITION_TEAMS:
		var idle := TeamStatus.label({})
		var pack := _make_pill_icon_button("TeamFlag%d" % i, idle, UIIcons.team_banner(i, PILL_ICON_SIZE))
		var button: Button = pack.button
		button.toggle_mode = true
		button.button_group = group
		var active_style := UI.make_box(Color("e7d7b6", 0.94) if i == 0 else Color("dce2e0", 0.92), Color.TRANSPARENT, 2)
		button.add_theme_stylebox_override("pressed", active_style)
		button.add_theme_stylebox_override("hover_pressed", active_style)
		host._team_icon_rects.append(pack.icon)
		host._team_captions.append(pack.label)

		var overlay := Control.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.draw.connect(func(): _draw_team_icon_overlay(host, overlay, i))
		button.add_child(overlay)
		host._team_overlay_nodes.append(overlay)
		button.pressed.connect(host._on_team_card_pressed.bind(i))
		host.team_picker.add_child(button)
		host.team_cards.append(button)

	host._roster_sep = ColorRect.new()
	host._roster_sep.custom_minimum_size = Vector2(1, 26)
	host._roster_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._roster_sep.color = Color("bcae92", 0.55)
	host._roster_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.team_picker.add_child(host._roster_sep)

	var roster_pack  = _make_pill_icon_button("TeamRosterButton", GameText.battle_ui("expedition_formation_presenter.build_team_picker.roster_pack"), UIIcons.texture_at("party", PILL_ICON_SIZE))
	host.roster_pill_button = roster_pack.button
	host._roster_pill_icon = roster_pack.icon
	host._roster_pill_label = roster_pack.label
	host.roster_pill_button.pressed.connect(host.toggle_dual_roster)
	host.team_picker.add_child(host.roster_pill_button)

	host._team_sep = ColorRect.new()
	host._team_sep.custom_minimum_size = Vector2(1, 26)
	host._team_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._team_sep.color = Color("bcae92", 0.55)
	host._team_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.team_picker.add_child(host._team_sep)

	var oil_pack  = _make_pill_icon_button("TeamOilButton", GameText.battle_ui("expedition_formation_presenter.build_team_picker.oil_pack"), UIIcons.texture_at("oil", PILL_ICON_SIZE))
	host.oil_button = oil_pack.button
	host._oil_pill_icon = oil_pack.icon
	host._oil_pill_label = oil_pack.label
	host.oil_button.pressed.connect(host._toggle_oil_slip)
	host._oil_active_dot = Control.new()
	host._oil_active_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._oil_active_dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._oil_active_dot.visible = false
	host._oil_active_dot.draw.connect(func():
		var ds  = host._oil_active_dot.size
		host._oil_active_dot.draw_rect(Rect2(ds.x - 9.0, 4.0, 5.0, 5.0), Color("4f9468"))
		host._oil_active_dot.draw_rect(Rect2(ds.x - 8.0, 5.0, 2.0, 2.0), Color("d7f5de")))
	host.oil_button.add_child(host._oil_active_dot)
	host.team_picker.add_child(host.oil_button)

	host._charm_sep = ColorRect.new()
	host._charm_sep.custom_minimum_size = Vector2(1, 26)
	host._charm_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._charm_sep.color = Color("bcae92", 0.55)
	host._charm_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._charm_sep.visible = false
	host.team_picker.add_child(host._charm_sep)

	var charm_pack  = _make_pill_icon_button("TeamCharmButton", GameText.battle_ui("expedition_formation_presenter.build_team_picker.charm_pack"), UIIcons.texture_at("ema", PILL_ICON_SIZE))
	host.charm_prep_button = charm_pack.button
	host._charm_pill_icon = charm_pack.icon
	host._charm_pill_label = charm_pack.label
	host.charm_prep_button.visible = false
	host.charm_prep_button.pressed.connect(host._open_charm_menu)
	host.team_picker.add_child(host.charm_prep_button)

	host.charm_prep_popup = PopupMenu.new()
	host.charm_prep_popup.name = "TeamCharmMenu"
	host.charm_prep_popup.id_pressed.connect(host._on_charm_menu_selected)
	host.add_child(host.charm_prep_popup)

	host._supply_sep = ColorRect.new()
	host._supply_sep.custom_minimum_size = Vector2(1, 26)
	host._supply_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._supply_sep.color = Color("bcae92", 0.55)
	host._supply_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._supply_sep.visible = false
	host.team_picker.add_child(host._supply_sep)
	var supply_pack = _make_pill_icon_button("TeamSupplyButton", GameText.interface("expedition_supplies.button"), UIIcons.item_at("wind_reading_feather", PILL_ICON_SIZE))
	host.supply_prep_button = supply_pack.button
	host._supply_pill_icon = supply_pack.icon
	host._supply_pill_label = supply_pack.label
	host.supply_prep_button.visible = false
	host.supply_prep_button.pressed.connect(host._open_supply_menu)
	host.team_picker.add_child(host.supply_prep_button)
	host.supply_prep_popup = PopupMenu.new()
	host.supply_prep_popup.name = "TeamSupplyMenu"
	host.supply_prep_popup.id_pressed.connect(host._on_supply_menu_selected)
	host.add_child(host.supply_prep_popup)

	_on_team_card_pressed(host, 0)
	host._team_picker_initialized = true
	host._apply_region_ui_theme(0, true)


static func _supplies_for_selected_team(host: Control) -> Dictionary:
	var prep: Dictionary = host.team_prep.get(host.selected_team, {})
	var supplies: Variant = prep.get("supplies", {})
	return supplies if supplies is Dictionary else {}


static func _open_supply_menu(host: Control) -> void:
	if host.supply_prep_popup == null or host.supply_prep_button == null:
		return
	var supplies := _supplies_for_selected_team(host)
	var stage_id := String(supplies.get("stage_id", ""))
	if stage_id.is_empty():
		return
	host.close_dual_roster()
	close_oil_slip(host)
	host.sound_requested.emit("paper", -17.0)
	host.supply_prep_popup.clear()
	var defs := [
		{"id": "wind_reading_feather", "field": "scout"},
		{"id": "field_medkit", "field": "medkit"},
		{"id": "hanami_bento", "field": "bento"},
	]
	var owned: Dictionary = supplies.get("owned", {})
	for i in defs.size():
		var item_id := String(defs[i].id)
		var active := bool(supplies.get(String(defs[i].field), false))
		var qty := int(owned.get(item_id, 0))
		var caption := GameText.interface("expedition_supplies.menu_cancel") % String(Glossary.ITEMS.get(item_id, item_id)) if active else GameText.interface("expedition_supplies.menu_prepare") % [String(Glossary.ITEMS.get(item_id, item_id)), qty]
		host.supply_prep_popup.add_item(caption, i)
		var target := "%d:%s%s" % [host.selected_team, stage_id, ":cancel" if active else ""]
		host.supply_prep_popup.set_item_metadata(i, "%s@%s" % [item_id, target])
		var festival_blocked := item_id == "hanami_bento" and not active and not bool(supplies.get("festival", false))
		host.supply_prep_popup.set_item_disabled(i, (not active and qty <= 0) or festival_blocked)
	if bool(supplies.get("scout", false)):
		host.supply_prep_popup.add_separator()
		var entry_id := 20
		for wave_raw in supplies.get("scout_waves", []):
			var wave: Dictionary = wave_raw
			host.supply_prep_popup.add_item(GameText.interface("expedition_supplies.scout_wave") % int(wave.get("wave", 0)), entry_id)
			host.supply_prep_popup.set_item_disabled(host.supply_prep_popup.item_count - 1, true)
			entry_id += 1
			for enemy_raw in wave.get("enemies", []):
				var enemy: Dictionary = enemy_raw
				var cells: Array[String] = []
				for cell in enemy.get("cells", []):
					cells.append("(%d,%d)" % [int(cell.x), int(cell.y)])
				var text := GameText.interface("expedition_supplies.scout_enemy") % [String(enemy.get("name", "")), int(enemy.get("quantity", 0)), "、".join(cells)]
				host.supply_prep_popup.add_item(text, entry_id)
				host.supply_prep_popup.set_item_disabled(host.supply_prep_popup.item_count - 1, true)
				entry_id += 1
	host.supply_prep_popup.reset_size()
	var anchor: Rect2 = host.supply_prep_button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, host.supply_prep_button.size)
	var bounds := host.get_viewport().get_visible_rect()
	if not host.supply_prep_popup.is_embedded():
		var viewport_to_screen := host.get_screen_transform() * host.get_global_transform_with_canvas().affine_inverse()
		anchor = viewport_to_screen * anchor
		var window := host.get_window()
		bounds = Rect2(Vector2(window.position), Vector2(window.size))
	var popup_position := HoverPlacement.place(anchor, Vector2(host.supply_prep_popup.size), bounds.grow(-HoverPlacement.MARGIN), 4.0)
	host.supply_prep_popup.position = Vector2i(popup_position)
	host.supply_prep_popup.popup()


static func _on_supply_menu_selected(host: Control, id: int) -> void:
	if host.supply_prep_popup == null or id >= 20:
		return
	var index: int = host.supply_prep_popup.get_item_index(id)
	if index < 0:
		return
	var target := String(host.supply_prep_popup.get_item_metadata(index))
	if not target.is_empty():
		host.sound_requested.emit("seal", -14.0)
		host.bag_item_use_requested.emit(target)


static func _refresh_team_supply_button(host: Control) -> void:
	if host.supply_prep_button == null or host._supply_sep == null:
		return
	var supplies := _supplies_for_selected_team(host)
	var owned: Dictionary = supplies.get("owned", {})
	var owned_total := int(owned.get("wind_reading_feather", 0)) + int(owned.get("field_medkit", 0)) + int(owned.get("hanami_bento", 0))
	var active_count := int(bool(supplies.get("scout", false))) + int(bool(supplies.get("medkit", false))) + int(bool(supplies.get("bento", false)))
	var show_button := not String(supplies.get("stage_id", "")).is_empty() and (owned_total > 0 or active_count > 0)
	host.supply_prep_button.visible = show_button
	host._supply_sep.visible = show_button
	host.supply_prep_button.disabled = not host.provider_available or host._departing or host._selected_team_locked()
	if not show_button:
		return
	var t: Dictionary = host._active_ui_theme()
	var dark := bool(t.get("dark", false))
	var surf: StringName = &"dark" if dark else &"light"
	var icon_id := "field_medkit" if bool(supplies.get("medkit", false)) else "hanami_bento" if bool(supplies.get("bento", false)) else "wind_reading_feather"
	host._supply_pill_icon.texture = UIIcons.item_at(icon_id, PILL_ICON_SIZE, surf)
	host._supply_pill_label.text = GameText.interface("expedition_supplies.button_active") % active_count if active_count > 0 else GameText.interface("expedition_supplies.button")
	host._supply_pill_label.add_theme_color_override("font_color", Color("f4cc72") if dark else UI.SEAL if active_count > 0 else Color(t.ink))
	host.supply_prep_button.accessibility_name = host._supply_pill_label.text


static func _make_pill_icon_button(node_name: String, caption: String, icon_tex: Texture2D) -> Dictionary:
	var btn  := Button.new()
	btn.name = node_name
	btn.accessibility_name = caption
	btn.custom_minimum_size = PILL_BUTTON_SIZE
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty  := StyleBoxEmpty.new()
	var hov := UI.make_box(Color("e5d8bc", 0.56), Color.TRANSPARENT, 2)
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("disabled", empty)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_stylebox_override("pressed", hov)

	var vbox  := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 2
	vbox.offset_right = -2
	btn.add_child(vbox)

	var icon_rect := UIIcons.make_texture_rect(icon_tex, PILL_ICON_SIZE)
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(icon_rect)

	var lbl  := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = caption
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.Typography.apply(lbl, &"caption")
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", UI.INK)
	vbox.add_child(lbl)

	return {"button": btn, "icon": icon_rect, "label": lbl}


static func _toggle_oil_slip(host: Control) -> void:
	if host.oil_slip == null or host.oil_button == null:
		return
	if host.oil_slip.visible:
		close_oil_slip(host)
		return
	host.close_dual_roster()
	host.close_formation()
	if host.chapter_popup != null and host.chapter_popup.visible:
		host.chapter_popup.hide()
	host.sound_requested.emit("paper", -17.0)
	var forge_snap: Dictionary = host._projection.get("forge", {})
	host.oil_slip.open_above(host.oil_button, forge_snap, host.selected_team)


static func close_oil_slip(host: Control) -> void:
	if host.oil_slip != null and host.oil_slip.visible:
		host.oil_slip.close()


static func _refresh_team_oil_button(host: Control) -> void:
	if host.oil_button == null:
		return
	var forge_snap: Dictionary = host._projection.get("forge", {})
	var team_oils: Array = forge_snap.get("team_oils", [])
	var entry: Dictionary = team_oils[host.selected_team] if host.selected_team < team_oils.size() else {}
	var active_id  := String(entry.get("id", ""))
	var active_name  := String(entry.get("name", ""))
	var charges  := int(entry.get("charges", 0))
	var t  = host._active_ui_theme()
	var dark  := bool(t.get("dark", false))
	var surf: StringName = &"dark" if dark else &"light"
	if not active_id.is_empty() and charges > 0:
		var lbl_txt  := GameText.battle_ui("expedition_formation_presenter.refresh_team_oil_button.lbl_txt") % charges
		host.oil_button.accessibility_name = GameText.battle_ui("expedition_formation_presenter.refresh_team_oil_button.host_oil_button_text") % [active_name.left(2), charges]
		if host._oil_pill_icon != null:
			host._oil_pill_icon.texture = UIIcons.item_at("oil_" + active_id, PILL_ICON_SIZE, surf)
		if host._oil_pill_label != null:
			host._oil_pill_label.text = lbl_txt
			host._oil_pill_label.add_theme_color_override("font_color", Color("72e0a8") if dark else UI.GREEN)
		if host._oil_active_dot != null:
			host._oil_active_dot.visible = true
	else:
		host.oil_button.accessibility_name = GameText.battle_ui("expedition_formation_presenter.build_team_picker.oil_pack")
		if host._oil_pill_icon != null:
			host._oil_pill_icon.texture = UIIcons.texture_at("oil", PILL_ICON_SIZE, surf)
		if host._oil_pill_label != null:
			host._oil_pill_label.text = GameText.battle_ui("expedition_formation_presenter.build_team_picker.oil_pack")
			host._oil_pill_label.add_theme_color_override("font_color", Color(t.ink))
		if host._oil_active_dot != null:
			host._oil_active_dot.visible = false
	if host.oil_slip != null and host.oil_slip.visible:
		host.oil_slip.present(forge_snap, host.selected_team)


static func _bag_owned_qty(host: Control, item_id: String) -> int:
	var bag: Dictionary = host._projection.get("bag", {})
	for s_raw in bag.get("slots", []):
		if s_raw is Dictionary and String(s_raw.get("kind", "")) == "item" and String(s_raw.get("id", "")) == item_id:
			return int(s_raw.get("qty", 0))
	return 0


static func _open_charm_menu(host: Control) -> void:
	if host.charm_prep_popup == null or host.charm_prep_button == null:
		return
	var charms: Dictionary = (host._projection.get("bag", {}) as Dictionary).get("charms", {})
	var defs  := [
		{"id": "fortune_omamori", "name": Glossary.ITEMS["fortune_omamori"], "wins_key": "fortune_wins", "desc": GameText.battle_ui("expedition_formation_presenter.open_charm_menu.desc")},
		{"id": "swift_edict", "name": Glossary.ITEMS["swift_edict"], "wins_key": "edict_wins", "desc": GameText.battle_ui("expedition_formation_presenter.open_charm_menu.desc_2")},
		{"id": "war_drum_order", "name": Glossary.ITEMS["war_drum_order"], "wins_key": "drum_wins", "desc": GameText.battle_ui("expedition_formation_presenter.open_charm_menu.desc_3")},
	]
	host.charm_prep_popup.clear()
	for i in defs.size():
		var d: Dictionary = defs[i]
		var iid  := String(d.id)
		var qty  = _bag_owned_qty(host, iid)
		var active_w  := int(charms.get(String(d.wins_key), 0))
		var status_s  := (GameText.battle_ui("expedition_formation_presenter.open_charm_menu.status_s") % [active_w, qty]) if active_w > 0 else (GameText.battle_ui("expedition_formation_presenter.open_charm_menu.status_s_2") % qty)
		host.charm_prep_popup.add_item(CopyFormat.meta("%s（%s）" % [String(d.name), status_s], String(d.desc)), i)
		host.charm_prep_popup.set_item_metadata(i, iid)
		host.charm_prep_popup.set_item_disabled(i, qty <= 0 or active_w >= BagShop.MAX_CHARM_WINS)
	host.charm_prep_popup.add_separator()
	host.charm_prep_popup.add_item(GameText.battle_ui("expedition_formation_presenter.open_charm_menu"), 99)
	host.charm_prep_popup.set_item_metadata(host.charm_prep_popup.item_count - 1, "__shop__")
	var r  = host.charm_prep_button.get_global_rect()
	host.charm_prep_popup.position = Vector2i(int(r.position.x), int(r.position.y - 132.0))
	host.charm_prep_popup.popup()


static func _on_charm_menu_selected(host: Control, id: int) -> void:
	if host.charm_prep_popup == null:
		return
	var idx  = host.charm_prep_popup.get_item_index(id)
	if idx < 0:
		return
	var meta  := String(host.charm_prep_popup.get_item_metadata(idx))
	if meta == "__shop__":
		host.shop_requested.emit("staples")
	elif not meta.is_empty():
		host.sound_requested.emit("seal", -14.0)
		host.bag_item_use_requested.emit(meta)


static func _refresh_team_charm_button(host: Control) -> void:
	if host.charm_prep_button == null or host._charm_sep == null:
		return
	var charms: Dictionary = (host._projection.get("bag", {}) as Dictionary).get("charms", {})
	var fw  := int(charms.get("fortune_wins", 0))
	var ew  := int(charms.get("edict_wins", 0))
	var dw  := int(charms.get("drum_wins", 0))
	var owned_total  = _bag_owned_qty(host, "fortune_omamori") + _bag_owned_qty(host, "swift_edict") + _bag_owned_qty(host, "war_drum_order")
	var active_parts: Array[String] = []
	if fw > 0:
		active_parts.append(GameText.battle_ui("expedition_formation_presenter.refresh_team_charm_button") % fw)
	if ew > 0:
		active_parts.append(GameText.battle_ui("expedition_formation_presenter.refresh_team_charm_button_2") % ew)
	if dw > 0:
		active_parts.append(GameText.battle_ui("expedition_formation_presenter.refresh_team_charm_button_3") % dw)
	var show_btn  = (not active_parts.is_empty()) or (owned_total > 0)
	host.charm_prep_button.visible = show_btn
	host._charm_sep.visible = show_btn
	if not show_btn:
		return
	var t  = host._active_ui_theme()
	var dark  := bool(t.get("dark", false))
	var surf: StringName = &"dark" if dark else &"light"
	if host._charm_pill_icon != null:
		host._charm_pill_icon.texture = UIIcons.item_at("fortune_omamori", PILL_ICON_SIZE, surf) if not active_parts.is_empty() else UIIcons.texture_at("ema", PILL_ICON_SIZE, surf)
	if active_parts.size() == 1:
		host.charm_prep_button.accessibility_name = active_parts[0]
		if host._charm_pill_label != null:
			host._charm_pill_label.text = CopyFormat.split_meta(active_parts[0])[-1]
			host._charm_pill_label.add_theme_color_override("font_color", Color("f4cc72") if dark else UI.SEAL)
	elif active_parts.size() > 1:
		host.charm_prep_button.accessibility_name = GameText.battle_ui("expedition_formation_presenter.refresh_team_charm_button.host_charm_prep_button_text") % active_parts.size()
		if host._charm_pill_label != null:
			host._charm_pill_label.text = GameText.battle_ui("expedition_formation_presenter.refresh_team_charm_button.host_charm_prep_button_text") % active_parts.size()
			host._charm_pill_label.add_theme_color_override("font_color", Color("f4cc72") if dark else UI.SEAL)
	else:
		host.charm_prep_button.accessibility_name = GameText.battle_ui("expedition_formation_presenter.build_team_picker.charm_pack")
		if host._charm_pill_label != null:
			host._charm_pill_label.text = GameText.battle_ui("expedition_formation_presenter.build_team_picker.charm_pack")
			host._charm_pill_label.add_theme_color_override("font_color", Color(t.ink))
	var tip_lines: Array[String] = []
	if not active_parts.is_empty():
		tip_lines.append(GameText.battle_ui("expedition_formation_presenter.refresh_team_charm_button_4") + " / ".join(active_parts))
	if owned_total > 0:
		tip_lines.append(GameText.battle_ui("expedition_formation_presenter.refresh_team_charm_button_5") % owned_total)


static func _draw_team_icon_overlay(host: Control, overlay: Control, team_idx: int) -> void:
	var t  = host._active_ui_theme()
	var dark  := bool(t.get("dark", false))
	var active  = (team_idx == host.selected_team)
	var accent  := (Color("f0765a") if dark else Color("b43726")) if team_idx == 0 else (Color("68b8ea") if dark else Color("2e5673"))
	# 选中态底部 2px 专属色条
	if active:
		overlay.draw_rect(Rect2(6.0, overlay.size.y - 2.0, overlay.size.x - 12.0, 2.0), accent)
	# 后台作战或布阵星火（右上角 5×5 像素朱金小钻）
	if host.team_snaps.has(team_idx):
		var sx  := overlay.size.x - 7.0
		var sy  := 5.0
		var spark_col  := Color("d96b2b") if String(host.team_snaps[team_idx].get("phase", "")) != "deploy" else Color("c9a45c")
		overlay.draw_rect(Rect2(sx - 1.0, sy, 3.0, 1.0), spark_col)
		overlay.draw_rect(Rect2(sx, sy - 1.0, 1.0, 3.0), spark_col)
		overlay.draw_rect(Rect2(sx, sy, 1.0, 1.0), Color("fff4d4"))


static func _refresh_team_icons(host: Control) -> void:
	var theme: Dictionary = host._active_ui_theme()
	var surface: StringName = &"dark" if bool(theme.get("dark", false)) else &"light"
	for i in host.team_cards.size():
		var icon: TextureRect = host._team_icon_rects[i]
		icon.texture = UIIcons.team_banner(i, PILL_ICON_SIZE, true, surface)
		icon.modulate.a = 1.0 if i == host.selected_team else 0.84
		host._team_overlay_nodes[i].queue_redraw()
		var caption: Label = host._team_captions[i]
		var snap: Dictionary = host.team_snaps.get(i, {})
		caption.text = TeamStatus.label(snap)
		caption.add_theme_color_override("font_color", Color(theme.ink))
		host.team_cards[i].accessibility_name = CopyFormat.meta(Glossary.team_name(i), caption.text)


static func _on_team_card_pressed(host: Control, index: int) -> void:
	if host.team_snaps.has(index):
		host.focus_team(index)
		return
	if host._team_picker_initialized and index == host.selected_team:
		host.toggle_dual_roster()
		return
	host._set_selected_team(index, true)


static func _on_reserve_hovered(host: Control, id: String, entered: bool) -> void:
	if not host.formation.selected_id.is_empty():
		return
	var target_slot  := -1
	if entered and not id.is_empty():
		for i in host.party_cards.size():
			if host.party_cards[i].member_id.is_empty():
				target_slot = i
				break
	for i in host.party_cards.size():
		if host.party_cards[i] is DeploymentCard:
			(host.party_cards[i] as DeploymentCard).set_invite_glow(i == target_slot)


static func _on_formation_selection_changed(host: Control, id: String) -> void:
	var has_sel  := not id.is_empty()
	for card in host.party_cards:
		if card is DeploymentCard:
			(card as DeploymentCard).set_invite_glow(has_sel)


static func _on_formation_drag_active(host: Control, active: bool) -> void:
	for card in host.party_cards:
		if card is DeploymentCard:
			(card as DeploymentCard).set_invite_glow(active or not host.formation.selected_id.is_empty())


static func _quick_toggle_member(host: Control, id: String) -> void:
	if id.is_empty():
		return
	for entry in host.party_entries:
		if str(entry.get("id", "")) == id:
			host.party_remove_requested.emit(id)
			return
	for i in host.party_cards.size():
		if host.party_cards[i].member_id.is_empty():
			host.party_slot_requested.emit(id, i)
			return


static func _slot_pressed(host: Control, slot: int) -> void:
	if host.formation.visible:
		if not host.formation.selected_id.is_empty():
			host.party_slot_requested.emit(host.formation.selected_id, slot)
	elif slot < host.party_entries.size():
		host.party_member_requested.emit(String(host.party_entries[slot].id))
	else:
		host._toggle_formation()


static func present_party(host: Control, projection: Dictionary) -> void:
	host._projection = projection
	if host.dual_roster != null:
		host.dual_roster.present(projection, host.selected_team)
	_refresh_team_oil_button(host)
	_refresh_team_charm_button(host)
	_refresh_team_supply_button(host)
	host._refresh_active_charm(projection.get("camp_npcs", {}).get("active_charm", {}))
	# 编队网格显示的是**选中那一队**的成员，不是"全部出战成员"。
	var teams: Array = projection.get("teams", [])
	var row: Dictionary = teams[host.selected_team] if host.selected_team < teams.size() else {}
	var deployed: Array = row.get("ids", projection.get("party", []))
	var limit  := int(row.get("cap", projection.get("party_limit", deployed.size())))
	var cost  := int(row.get("cost", projection.get("party_cost", 0)))
	var budget  := int(row.get("budget", projection.get("party_budget", 0)))
	var locked  := bool(row.get("locked", false))
	var other_busy  := {}
	for t in teams.size():
		if t == host.selected_team:
			continue
		var label  := str(teams[t].get("label", Glossary.team_name(t)))
		for mid in teams[t].get("ids", []):
			other_busy[str(mid)] = label
	var owned: Array = []
	for id in projection.get("members", {}):
		var data: Dictionary = projection.members[id]
		if not data.get("owned", false): continue
		var hero: Dictionary = data.hero
		owned.append({"id": id, "name": hero.name, "job": hero.job,
			"visual": str(hero.get("visual_id", "")), "level": int(data.member.get("level", 1)),
			"busy": str(other_busy.get(str(id), ""))})
	var entries: Array = []
	for id in deployed:
		var data: Dictionary = projection.get("members", {}).get(id, {})
		if data.is_empty():
			continue
		var hero: Dictionary = data.hero
		entries.append({"id": id, "name": hero.name, "job": hero.job,
			"visual": str(hero.get("visual_id", "")), "level": int(data.member.get("level", 1))})
	var signature  := JSON.stringify([owned, entries, limit, cost, budget, host.selected_team, locked])
	if signature == host._party_signature: return
	host._party_signature = signature
	if host._departing and host.party_entries != entries: host._cancel_departure()
	host.party_entries = entries
	if locked:
		host.close_formation()
	host.formation.present(owned, deployed)
	host.formation.set_budget(cost, budget)
	while host.party_cards.size() > limit:
		host.party_cards.pop_back().free()
	while host.party_cards.size() < limit:
		var card  := DeploymentCard.new()
		card.toggle_mode = false
		card.set_meta("ui_allow_caption_trim", true)
		var slot  = host.party_cards.size()
		card.slot_index = slot
		card.slot_role = SLOT_ROLES[slot] if slot < SLOT_ROLES.size() else GameText.battle_ui("expedition_formation_presenter.present_party.card_slot_role")
		card.pressed.connect(host._slot_pressed.bind(slot))
		card.right_clicked.connect(func(id): host.party_remove_requested.emit(id))
		card.drag_removed.connect(func(id):
			host.sound_requested.emit("wood", -16.0)
			host.party_remove_requested.emit(id))
		card.shelf = host.formation
		card.member_dropped.connect(func(id): host.party_slot_requested.emit(id, slot))
		host.party_grid.add_child(card)
		host.party_cards.append(card)
		card.set_motion_enabled(host._motion_enabled)
	for i in limit:
		var card = host.party_cards[i]
		var entry: Dictionary = entries[i] if i < entries.size() else {}
		card.slot_index = i
		card.slot_role = SLOT_ROLES[i] if i < SLOT_ROLES.size() else GameText.battle_ui("expedition_formation_presenter.present_party.card_slot_role")
		card.member_id = str(entry.get("id", ""))
		card.set_cover("")
		card.caption.text = str(entry.get("name", "＋"))
		card.status.text = ""
		if not entry.is_empty():
			card.set_cover(entry.visual)
			card.status.text = CopyFormat.level(int(entry.level))
		card._arrange()
	host.party_count.text = "%d / %d%s" % [entries.size(), limit, GameText.battle_ui("expedition_formation_presenter.present_party.host_party_count_text") if locked else ""]
	host.party_empty.visible = entries.is_empty()
	host.party_grid.visible = limit > 0
	host.team_button.disabled = locked
	_refresh_team_icons(host)
	host._arrange()
	host._refresh_buttons()
