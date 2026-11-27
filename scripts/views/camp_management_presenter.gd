class_name CampManagementPresenter
extends RefCounted
## Snapshot presentation logic for CampManagement: expansion costs/capacity/results, storehouse cargo bays, bay plaques, courtyard tooltips, and ledger popover.
## Stateless static presenter operating on host: Control (zero RefCounted back-references).

const CampContract = preload("res://scripts/contracts/camp_contract.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const ResourceText = preload("res://scripts/views/resource_text.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const LevelBadge = preload("res://scripts/views/level_badge.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const ProceduralBuildings = preload("res://scripts/views/camp_buildings_procedural.gd")
const StorehouseStage = preload("res://scripts/views/camp_storehouse_stage.gd")
const StorehouseBayContainer = preload("res://scripts/views/storehouse_bay_container.gd")
const TeahouseStage = preload("res://scripts/views/recruit_teahouse_stage.gd")
const RecruitDossier = preload("res://scripts/views/camp_recruit_dossier.gd")
const ShopPageScene = preload("res://scenes/ui/pages/shop_page.tscn")
const CourtyardHeroes = preload("res://scripts/views/camp_courtyard_heroes.gd")
const CraftButtons = preload("res://scripts/views/camp_craft_buttons.gd")
const CampNpcPanel = preload("res://scripts/views/camp_npc_panel.gd")
const CourtyardNeighbors = preload("res://scripts/views/camp_courtyard_neighbors.gd")
const VenueNeighbors = preload("res://scripts/views/camp_venue_neighbors.gd")
const WelcomeCeremony = preload("res://scripts/views/camp_welcome_ceremony.gd")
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
			var label: Label = chip.get_child(1)
			# Single-line inline "持有 / 所需" eliminates the duplicate "还差" second row!
			label.text = "%s/%s" % [ResourceText.compact_amount(stock), ResourceText.compact_amount(amount)]
			label.add_theme_color_override("font_color", ESTATE_IVORY if stock >= amount else ESTATE_ALERT)
			var gap := maxi(0, amount - stock)
			var tip := "%s：现有 %s / 所需 %s" % [ResourceText.NAMES[key], host._number(stock), host._number(amount)]
			if gap > 0:
				tip += "（还差 %s）" % host._number(gap)
			tip += "\n点击直达库房聚焦对应货架"
			chip.tooltip_text = tip
	var reason: RichTextLabel = host.expansion.get_node("CampReason")
	var action: Dictionary = camp.action
	var missing := {}
	for key in ["gold", "wood", "iron"]:
		var gap := int(camp.upgrade.get(key, 0)) - int(snapshot.get(key, 0))
		if gap > 0:
			missing[key] = host._number(gap)
	if not capped and not missing.is_empty():
		reason.set_amounts(missing, "还差 ")
	else:
		reason.set_description(str(action.get("reason", "")))
	reason.tooltip_text = str(action.get("reason", ""))
	# Costs already show "持有/所需" inline in vermilion when short; only surface CampReason for non-material locks!
	reason.visible = not capped and not bool(action.get("ok", false)) and missing.is_empty()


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
		"Party": "%d/%d→%d" % [snapshot.party.size(), snapshot.party_limit, next_party] if rising.Party else "%d/%d" % [snapshot.party.size(), snapshot.party_limit],
		"Roster": "%d/%d→%d" % [snapshot.roster_count, snapshot.roster_limit, next_roster] if rising.Roster else "%d/%d" % [snapshot.roster_count, snapshot.roster_limit],
		"Jobs": "%d/%d→%d" % [snapshot.get("job_count", 0), snapshot.job_limit, next_job] if rising.Jobs else "%d/%d" % [snapshot.get("job_count", 0), snapshot.job_limit],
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
		var caption: RichTextLabel = tile.get_node("Body/Caption")
		var title: String = {"Party": "席位", "Roster": "名额", "Jobs": "职业"}[key]
		caption.set_description(title)
		var val_col: Color = ESTATE_GOLD if bool(rising[key]) else (ESTATE_ALERT if full else ESTATE_IVORY)
		tile.get_node("Body/Value").add_theme_color_override("font_color", val_col)
		tile.tooltip_text = title + (" · 已满\n" if full else "\n") + host._next(int(snapshot.get(entry[2], -1)))
		if key == "Party":
			tile.tooltip_text += CopyCatalog.CAMP["party_cap_tip_fmt"] % [snapshot.get("party_cost", 0), snapshot.get("party_budget", 0)]
		elif key == "Roster":
			var v_cnt: int = snapshot.get("lobby", []).size() if snapshot.has("lobby") else host._visitor_count
			host._roster_can_recruit = (not full) and v_cnt > 0
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if host._roster_can_recruit else Control.CURSOR_ARROW
			tile.focus_mode = Control.FOCUS_ALL if host._roster_can_recruit else Control.FOCUS_NONE
			if host._roster_can_recruit:
				tile.tooltip_text += "\n点击前往招贤馆招募新成员"
	host.capacity_grid.get_node("Training/Body/Caption").set_description("修习")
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
		var tip := "旅团名额 %d/%d" % [count, limit]
		if full:
			tip += "\n已满 · 点击前往主殿扩建（" + ("本阵 %d 级增加名额" % next_level if next_level > 0 else "已开放全部名额") + "）"
		else:
			tip += "\n尚有 %d 个空位可招贤" % (limit - count)
		host.roster_cap_plaque.tooltip_text = tip
	# Keep hidden backing label synced cleanly for any tooling/inspection
	var parts := PackedStringArray()
	if full:
		parts.append("旅团已满 %d/%d" % [count, limit])
		parts.append("本阵 %d 级增加名额" % next_level if next_level > 0 else "已开放全部名额")
	host.visitor_status.text = " · ".join(parts)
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
	if level <= previous:
		return
	if level != previous + 1 or not host.is_visible_in_tree():
		host.result_label.hide()
		return
	var parts := PackedStringArray(["本阵升至 %d 级" % level])
	for entry in [["level_cap", "修习上限"], ["party_limit", "每队出征上限"], ["roster_limit", "旅团名额"], ["job_limit", "职业容量"]]:
		var delta := int(snapshot.get(entry[0], 0)) - int(host._last_snapshot.get(entry[0], 0))
		if delta > 0:
			parts.append("%s +%d" % [entry[1], delta])
	host.result_label.tooltip_text = " · ".join(parts)
	host.result_label.text = host.result_label.tooltip_text
	host.result_label.show()
	if host.result_toast != null:
		host.result_toast.show()
	host.result_timer.start()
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
			var st_tw: Variant = host.create_tween()
			st_tw.tween_method(func(v: float):
				host._scroll_stamp_alpha = v
				if is_instance_valid(host._scroll_stamp_overlay):
					host._scroll_stamp_overlay.queue_redraw(), 1.0, 0.0, 1.45).set_delay(0.45)
		for entry in [["Training", "level_cap"], ["Party", "party_limit"], ["Roster", "roster_limit"], ["Jobs", "job_limit"]]:
			if int(snapshot.get(entry[1], 0)) <= int(host._last_snapshot.get(entry[1], 0)):
				continue
			var tile: Control = host.capacity_grid.get_node(entry[0])
			tile.self_modulate = Color("ffe4a8")
			var tween: Variant = host.create_tween()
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
		g_rate.text = "+%d / %d 秒" % [gold_tick, period]
		host.gold_plaque.tooltip_text = CopyCatalog.CAMP["gold_plaque_tip_fmt"] % [host._number(gold_stock), period, gold_tick]
		if host.storehouse_stage != null:
			host.storehouse_stage.set_bay_tooltip("gold", host.gold_plaque.tooltip_text)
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
	entries.append({"id": "metal", "name": UI.Resources.display_name("metals"), "amount": snapshot.get("metals", 0), "income": 0, "period": 43200, "remaining": ceili(float(snapshot.get("metal_remaining", 0)) / 60.0), "cap": snapshot.get("metal_cap", 3)})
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
			rate.text = "已凝满" if amount_val >= int(entry.cap) else "%.1f 小时后" % (float(entry.remaining) / 60.0) if int(entry.remaining) >= 60 else "%d 分钟后" % int(entry.remaining)
		else:
			rate.text = "+%d / %d 秒" % [income_val, int(entry.period)] if income_val > 0 else "—"
			rate.tooltip_text = CopyCatalog.CAMP["material_locked_tip"] if income_val <= 0 else rate.text
			rate.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_bay_plaque(host, tile, inactive)
		if id == "metal" and amount_val >= int(entry.cap):
			rate.add_theme_color_override("font_color", Color("9fd8f5"))
		var note := "星台每 12 小时凝结 1 枚，最多 %d 枚" % int(snapshot.get("metal_cap", 3)) if id == "metal" else str(entry.get("note", ""))
		tile.tooltip_text = "%s · 持有 %s\n%s\n%s" % [entry.name, host._number(amount_val), rate.text, note]
		if inactive:
			tile.tooltip_text += "\n点击前往招贤馆招募对应成员 →"
		if host.storehouse_stage != null:
			host.storehouse_stage.set_bay_tooltip(id, tile.tooltip_text)
	for tile in host.materials.get_children():
		if not ids.has(str(tile.name)):
			host.materials.remove_child(tile)
			tile.queue_free()
	if host.storehouse_stage != null:
		_sync_storehouse_bay_hover(host, host.storehouse_stage.focused_id)
	host._mithril_full = int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 3)))
	host._sync_dock_buttons()
	_update_courtyard_tooltips(host, snapshot)
	host._layout_storehouse_overlays.call_deferred()


static func _update_courtyard_tooltips(host: Control, snapshot: Dictionary) -> void:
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
	var v_cnt: int = snapshot.get("lobby", []).size() if snapshot.has("lobby") else host._visitor_count

	if host._hotspot_buttons.has("expansion"):
		var h_tip: String
		if completed:
			h_tip = "主殿 · Lv.%d · 已满级" % lvl
		elif capped:
			h_tip = "主殿 · Lv.%d · 当前上限已满" % lvl
		elif host._can_expand:
			h_tip = "主殿 · Lv.%d → %d 可扩建" % [lvl, lvl + 1]
		else:
			h_tip = "主殿 · Lv.%d · 资材不足" % lvl
		host._hotspot_buttons["expansion"].tooltip_text = h_tip
	if host._hotspot_buttons.has("store"):
		var m_txt := "秘银已满" if metals >= m_cap else "秘银 %d/%d" % [metals, m_cap]
		host._hotspot_buttons["store"].tooltip_text = "库房 · %s · 金币 %s" % [m_txt, ResourceText.compact_amount(gold_stock)]
	if host._hotspot_buttons.has("visitors"):
		var v_txt := "暂无可招募成员" if v_cnt <= 0 else ("旅团已满 %d/%d" % [r_cnt, r_lim] if r_cnt >= r_lim else "%d 位可招 · %d/%d" % [v_cnt, r_cnt, r_lim])
		host._hotspot_buttons["visitors"].tooltip_text = "招贤馆 · %s" % v_txt
	if host._hotspot_buttons.has("neighbors"):
		var c_npcs: Dictionary = snapshot.get("camp_npcs", {})
		var tea_rem := int(c_npcs.get("tea_spirit_remaining", 6))
		var n_txt := "茶兴 · 余 %d 次（有心愿）" % tea_rem if host._neighbors_attention else "茶兴 · 余 %d 次" % tea_rem
		host._hotspot_buttons["neighbors"].tooltip_text = "茶亭 · %s" % n_txt
	if host._hotspot_buttons.has("shop"):
		var s_txt := "今日行商在店 · 余 %d 笔" % host._caravan_offers_left if (host._caravan_active and host._caravan_offers_left > 0) else "特惠 · 百货 · 寄售"
		host._hotspot_buttons["shop"].tooltip_text = "万屋 · %s" % s_txt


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
			items.append(["coin", "金币", "+%s" % host._number(int(host._offline_reward.gold))])
		if int(host._offline_reward.get("wood", 0)) > 0:
			items.append(["wood", "木材", "+%s" % host._number(int(host._offline_reward.wood))])
		for raw in host._offline_reward.get("materials", []):
			var text := str(raw).strip_edges()
			var parts := text.split("+")
			if parts.size() >= 2:
				var m_name := parts[0].strip_edges()
				var m_key: Variant = ResourceText.NAMES.find_key(m_name)
				items.append([UI.resource_symbol(str(m_key)) if m_key != null else "reward", m_name, "+" + parts[1].strip_edges()])
		if int(host._offline_reward.get("metals", 0)) > 0:
			items.append(["metal", "秘银", "+%d" % int(host._offline_reward.metals)])
	if secs >= 5 and not items.is_empty():
		var hrs := secs / 3600
		var mins := (secs % 3600) / 60
		var dur := "%d时%d分" % [hrs, mins] if hrs > 0 else "%d分%d秒" % [mins, secs % 60]
		host.ledger_summary_label.text = "离线 %s · 上限8时" % dur
		for it in items:
			host.ledger_entries_box.add_child(_ledger_row(host, it[0], it[1], it[2]))
	else:
		host.ledger_summary_label.text = "当前入库效率 · 离线最多8时"
		host.ledger_entries_box.add_child(_ledger_row(host, "coin", "金币时产", "+%s / 时" % host._number(gold_hr)))
		host.ledger_entries_box.add_child(_ledger_row(host, "wood", "木材时产", "+%s / 时" % host._number(wood_hr)))
		for row in host._full_snapshot.get("material_rows", []):
			if int(row.get("income", 0)) > 0 and str(row.get("id", "")) != "wood":
				host.ledger_entries_box.add_child(_ledger_row(host, UI.resource_symbol(str(row.id)), str(row.name), "+%d / %d 秒" % [int(row.income), int(row.period)]))

	# Cross-system quiet footer links: Caravan Market countdown / shortcut & Forge Smelter bridge
	var hub: Dictionary = host._full_snapshot.get("camp_hub", {})
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 6)
	host.ledger_entries_box.add_child(footer_row)
	var caravan_link := Button.new()
	caravan_link.name = "LedgerCaravanLink"
	caravan_link.flat = true
	caravan_link.theme_type_variation = "CaptionQuietButton"
	caravan_link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caravan_link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	caravan_link.focus_mode = Control.FOCUS_NONE
	caravan_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	caravan_link.set_meta("ui_custom_audio", true)
	caravan_link.add_theme_color_override("font_color", UI.SEAL if bool(hub.get("caravan_active", false)) else ESTATE_SAND)
	if bool(hub.get("caravan_active", false)):
		caravan_link.text = "今日行商 ›"
		caravan_link.pressed.connect(func():
			host.sound_requested.emit("wood")
			host.set_ledger_open(false)
			host.open_shop_station("caravan"))
	else:
		var days_left := int(hub.get("caravan_next_days", 0))
		caravan_link.text = ("行商 %d 日后 ›" % days_left) if days_left > 0 else "历书 ›"
		caravan_link.pressed.connect(func():
			host.sound_requested.emit("paper")
			host.set_ledger_open(false)
			host.almanac_requested.emit())
	footer_row.add_child(caravan_link)
	var smelt_link := Button.new()
	smelt_link.name = "LedgerSmeltLink"
	smelt_link.flat = true
	smelt_link.theme_type_variation = "CaptionQuietButton"
	smelt_link.focus_mode = Control.FOCUS_NONE
	smelt_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	smelt_link.set_meta("ui_custom_audio", true)
	smelt_link.text = "熔炉 ›"
	smelt_link.add_theme_color_override("font_color", ESTATE_GOLD)
	smelt_link.pressed.connect(func():
		host.sound_requested.emit("wood")
		host.set_ledger_open(false)
		host.forge_smelt_requested.emit(host._focused_smelt_mat if not host._focused_smelt_mat.is_empty() else "iron"))
	footer_row.add_child(smelt_link)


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


