extends RefCounted
## Projects volume entries into directory cards, counts and navigation.


const Typography = preload("res://scripts/views/shared/typography.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")
const CodexCard = preload("res://scripts/views/codex/codex_card.gd")
const AlmanacCatalog = preload("res://scripts/models/codex_almanac_catalog.gd")
const ItemCatalog = preload("res://scripts/models/codex_item_catalog.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Expedition = preload("res://scripts/models/expedition.gd")


static func _load_catalogs(host: Control) -> void:
	var text  := FileAccess.get_file_as_string("res://data/character_almanac.json")
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		host.almanac = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(parsed)
	for hero in Codex.Data.HEROES:
		host.visual_members[String(hero.visual_id)] = String(hero.id)

	var m_play  := Codex.playable_monster_ids()
	var m_up: Array[String] = []
	for role in host.library.roles("Monsters"):
		var id  := String(role.id)
		if not m_play.has(id):
			m_up.append(id)
	m_up.sort()
	host.playable_order["monsters"] = m_play
	host.upcoming_order["monsters"] = m_up
	host.volume_order["monsters"] = m_play + m_up

	var h_play  := Codex.playable_human_ids()
	var h_up: Array[String] = []
	for role in host.library.roles("Humans"):
		var id  := String(role.id)
		if not h_play.has(id):
			h_up.append(id)
	h_up.sort()
	host.playable_order["humans"] = h_play
	host.upcoming_order["humans"] = h_up
	host.volume_order["humans"] = h_play + h_up

	var n_play  := CampNpcs.all_ids()
	host.playable_order["neighbors"] = n_play
	host.upcoming_order["neighbors"] = []
	host.volume_order["neighbors"] = n_play


static func _available_lineages(host: Control, volume: String, include_upcoming: bool) -> Array[String]:
	var out: Array[String] = []
	for id in host.playable_order.get(volume, []):
		var g  := String(id).get_slice("/", 1)
		if not g.is_empty() and not out.has(g):
			out.append(g)
	if include_upcoming:
		for id in host.upcoming_order.get(volume, []):
			var g  := String(id).get_slice("/", 1)
			if not g.is_empty() and not out.has(g):
				out.append(g)
	return out


static func _rebuild_lineage_bar(host: Control) -> void:
	if host._brush_tween != null:
		host._brush_tween.kill()
	host._brush_progress = 1.0
	for child in host.lineage_bar.get_children():
		host.lineage_bar.remove_child(child)
		child.queue_free()
	host.lineage_buttons.clear()
	_add_lineage_button(host, "", GameText.codex_ui("achievement_page.ready"))
	if host.active_volume == "neighbors":
		for g in CampNpcs.GROUPS:
			_add_lineage_button(host, String(g), String(g))
		_sync_lineage_pressed(host)
		return
	var groups  = _available_lineages(host, host.active_volume, host.rumors_expanded)
	if not host.active_lineage.is_empty() and not groups.has(host.active_lineage):
		host.active_lineage = ""
	for group in groups:
		var title  := String(Library.GROUPS.get(group, group))
		_add_lineage_button(host, group, title)
	_sync_lineage_pressed(host)


static func _add_lineage_button(host: Control, group: String, title: String) -> void:
	var btn  := Button.new()
	btn.name = "Lineage_" + ("All" if group.is_empty() else group)
	btn.text = title
	btn.toggle_mode = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(btn, &"section")
	btn.add_theme_font_size_override("font_size", 12)
	host._apply_ink_tab_skin(btn, true, true)
	btn.pressed.connect(func():
		host.sound_requested.emit("ink_brush")
		host.active_lineage = group
		_sync_lineage_pressed(host)
		host._animate_brush_stroke(btn)
		_apply_filters(host, true))
	host.lineage_bar.add_child(btn)
	host.lineage_buttons[group] = btn


static func _sync_lineage_pressed(host: Control) -> void:
	for key in host.lineage_buttons:
		host.lineage_buttons[key].set_pressed_no_signal(key == host.active_lineage)
		host.lineage_buttons[key].queue_redraw()


static func _rebuild_cards(host: Control) -> void:
	for grid in [host.gallery_grid, host.upcoming_grid]:
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
	host.cards.clear()
	for id in host.playable_order.get(host.active_volume, []):
		_spawn_card(host, String(id), host.gallery_grid)
	for id in host.upcoming_order.get(host.active_volume, []):
		_spawn_card(host, String(id), host.upcoming_grid)
	host._update_grid_columns()


static func _spawn_card(host: Control, id: String, parent_grid: GridContainer) -> void:
	var card  := CodexCard.new()
	card.name = "CodexCard_" + id.replace("/", "_")
	card.set_motion_enabled(host.motion_enabled)
	card.pressed.connect(func():
		if host.is_detail_open() and host.active_detail_id == id:
			host._trigger_stage_demo()
		else:
			host.open_entry(host.active_volume, id, true, ""))
	parent_grid.add_child(card)
	host.cards[id] = card


static func _refresh_header(host: Control) -> void:
	var cur  := 0
	var total  := 1
	if host.active_volume == CodexContract.VOLUME_ALMANAC:
		var live_ctx: Dictionary = host.almanac_spread.live_context if host.almanac_spread != null else {}
		var alm_counts  := AlmanacCatalog.summary_counts(AlmanacCatalog.resolve_entries(host.climate_chronicle, live_ctx))
		cur = int(alm_counts.collected)
		total = maxi(1, int(alm_counts.total))
		if host.tally_label != null:
			host.tally_label.text = "%d / %d" % [cur, total]
	elif host.active_volume == CodexContract.VOLUME_REGIONS:
		var r_done  := 0
		var cleared_map  := {}
		for item in host.codex_data.get("cleared_stages", []):
			cleared_map[Codex.Data.canonical_stage_id(String(item))] = true
		for ri in Codex.Data.REGIONS.size():
			var boss_stage  := ri * Codex.Data.STAGES_PER_REGION + (Codex.Data.STAGES_PER_REGION - 1)
			if cleared_map.has(Expedition.stage_id_at(boss_stage)):
				r_done += 1
		if host.tally_label != null:
			host.tally_label.text = "%d / %d" % [r_done, Codex.Data.REGIONS.size()]
	elif host.active_volume == CodexContract.VOLUME_ITEMS:
		var item_counts  := ItemCatalog.summary_counts(ItemCatalog.resolve_entries(host.presentation))
		if host.tally_label != null:
			host.tally_label.text = "%d / %d" % [int(item_counts.collected), int(item_counts.total)]
	else:
		var m_done  := int(host.codex_data.get("monsters_defeated", 0))
		var m_total  := int(host.codex_data.get("monsters_total", Codex.playable_monster_ids().size()))
		var h_done  := int(host.codex_data.get("humans_recruited", 0))
		var h_total  := int(host.codex_data.get("humans_total", Codex.playable_human_ids().size()))
		var n_done  := int(host.codex_data.get("neighbors_met", 0))
		var n_total  := int(host.codex_data.get("neighbors_total", CampNpcs.NPCS.size()))
		cur = m_done if host.active_volume == "monsters" else (n_done if host.active_volume == "neighbors" else h_done)
		total = m_total if host.active_volume == "monsters" else (n_total if host.active_volume == "neighbors" else h_total)
		if host.tally_label != null:
			host.tally_label.text = "%d / %d" % [cur, total]

	var unread_m  := int(host.codex_data.get("unread_monsters", 0))
	var unread_h  := int(host.codex_data.get("unread_humans", 0))
	var unread_n  := int(host.codex_data.get("unread_neighbors", 0))
	var unread_total  := unread_m + unread_h + unread_n
	if host.volume_dots.has("monsters"):
		host.volume_dots["monsters"].visible = unread_m > 0
	if host.volume_dots.has("humans"):
		host.volume_dots["humans"].visible = unread_h > 0
	if host.volume_dots.has("neighbors"):
		host.volume_dots["neighbors"].visible = unread_n > 0
	if host.volume_dots.has("items"):
		host.volume_dots["items"].visible = false
	if host.volume_dots.has("regions"):
		host.volume_dots["regions"].visible = false
	if host.volume_dots.has("almanac"):
		host.volume_dots["almanac"].visible = false
	if host.unread_jump_btn != null:
		host.unread_jump_btn.visible = unread_total > 0 and host.active_volume != CodexContract.VOLUME_ALMANAC and host.active_volume != CodexContract.VOLUME_REGIONS and host.active_volume != CodexContract.VOLUME_ITEMS
		if host.unread_jump_btn.visible:
			host.unread_jump_btn.text = GameText.codex_ui("codex_volume_presenter.refresh_header.host_unread_jump_btn_text") % unread_total


static func _jump_to_next_unread(host: Control) -> void:
	var search_order: Array[String] = []
	if host.active_volume in CodexContract.DATA_VOLUMES:
		search_order.append(host.active_volume)
	for vol in CodexContract.DATA_VOLUMES:
		if not search_order.has(vol):
			search_order.append(vol)
	for vol in search_order:
		for id in host.playable_order.get(vol, []):
			var sid  := String(id)
			if _is_unread(host, vol, sid):
				if vol == host.active_volume and not host.active_lineage.is_empty():
					host.active_lineage = ""
					_sync_lineage_pressed(host)
					_apply_filters(host, false)
				host.open_entry(vol, sid, true, "")
				return


static func _entry_state(host: Control, volume: String, id: String) -> String:
	if volume == "neighbors":
		var ninfo: Dictionary = host.codex_data.get("neighbors", {}).get(id, {})
		if bool(ninfo.get("met", false)):
			return "recruited"
		var camp_lvl  := int(host.presentation.get("camp", {}).get("level", 1))
		if not CampNpcs.is_unlocked(id, camp_lvl):
			return "upcoming"
		return "unseen"
	if volume == "monsters":
		var info: Dictionary = host.codex_data.get("monsters", {}).get(id, {})
		if info.is_empty():
			if Codex.encounter_catalog().has(id):
				return "unseen"
			return "upcoming"
		if bool(info.get("defeated", false)):
			return "defeated"
		if bool(info.get("seen", false)):
			return "seen"
		return "unseen"
	var hinfo: Dictionary = host.codex_data.get("humans", {}).get(id, {})
	if not hinfo.is_empty():
		if bool(hinfo.get("recruited", false)):
			return "recruited"
		var member_id  := String(host.visual_members.get(id, ""))
		var mdata: Dictionary = host.presentation.get("members", {}).get(member_id, {})
		if not mdata.is_empty() and not bool(mdata.get("unlocked", true)):
			return "locked"
		return "unrecruited"
	if host.visual_members.has(id):
		var member_id  := String(host.visual_members[id])
		var mdata: Dictionary = host.presentation.get("members", {}).get(member_id, {})
		if bool(mdata.get("owned", false)):
			return "recruited"
		return "locked" if not bool(mdata.get("unlocked", true)) else "unrecruited"
	return "upcoming"


static func _is_unread(host: Control, volume: String, id: String) -> bool:
	var bkey  := "humans" if volume == "humans" else ("neighbors" if volume == "neighbors" else "monsters")
	var bucket: Dictionary = host.codex_data.get(bkey, {})
	return bool(bucket.get(id, {}).get("unread", false))


static func _plate_serial_of(host: Control, volume: String, id: String) -> int:
	var order: Array = host.volume_order.get(volume, [])
	var idx  := order.find(id)
	return idx + 1 if idx >= 0 else 1


static func _concise_place(host: Control, enc_meta: Dictionary) -> String:
	var raw  := String(enc_meta.get("clue", "")).strip_edges()
	if raw.is_empty():
		return ""
	raw = raw.replace("镇守", "").replace("（区域决斗）", "").replace("出没于", "").strip_edges()
	var segs  := raw.split(" · ")
	if segs.size() == 2 and segs[1].begins_with("第"):
		return "%s%s" % [segs[1].strip_edges(), segs[0].strip_edges()]
	return raw


static func _refresh_cards(host: Control) -> void:
	var catalog  := Codex.encounter_catalog()
	for id in host.cards:
		var card: Button = host.cards[id]
		var state  = _entry_state(host, host.active_volume, id)
		var unread  = _is_unread(host, host.active_volume, id)
		var serial  = _plate_serial_of(host, host.active_volume, id)
		if host.active_volume == "neighbors":
			var npc  := CampNpcs.npc_of(id)
			var ninfo: Dictionary = host.codex_data.get("neighbors", {}).get(id, {})
			var met  = state == "recruited"
			var blv  := int(ninfo.get("bond_level", 0))
			var btitle  := String(ninfo.get("bond_title", CampNpcs.bond_title(blv)))
			var tip  := ""
			if met:
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip") % [String(npc.get("name", "")), String(npc.get("title", "")), blv, btitle]
			elif state == "upcoming":
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_2") % int(npc.get("unlock_camp", 1))
			else:
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_3")
			var btag  := (GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_3") if blv >= 3 else "") if met else ""
			card.configure(host.library, id, host.active_volume, String(npc.get("name", "")), state, false, unread, tip, serial, btag)
			card.set_selected(host.is_detail_open() and host.active_detail_id == id)
			continue
		var is_boss  = host.active_volume == "monsters" and bool(catalog.get(id, {}).get("boss", false))
		var title  = host.library.title(id)
		var tip  := ""
		if host.active_volume == "monsters":
			var enc_meta: Dictionary = catalog.get(id, {})
			var place  = _concise_place(host, enc_meta)
			if state == "unseen":
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_4") % (place if not place.is_empty() else GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_5"))
			elif state == "seen":
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_6") % title
			elif state == "defeated":
				var kills  := int(host.codex_data.get("monsters", {}).get(id, {}).get("kills", 0))
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_7") % [title, kills]
			else:
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_8") % title
		else:
			if state == "recruited":
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_9") % title
			elif state == "unrecruited":
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_10") % title
			elif state == "locked":
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_11") % title
			else:
				tip = GameText.codex_ui("codex_volume_presenter.refresh_cards.tip_12") % title
		card.configure(host.library, id, host.active_volume, title, state, is_boss, unread, tip, serial)
		card.set_selected(host.is_detail_open() and host.active_detail_id == id)
	_apply_filters(host, false)


static func _matches_entry(host: Control, id: String) -> bool:
	if host.active_lineage.is_empty():
		return true
	if host.active_volume == CodexContract.VOLUME_NEIGHBORS:
		return String(CampNpcs.npc_of(id).get("group", "")) == host.active_lineage
	return id.get_slice("/", 1) == host.active_lineage


static func _apply_filters(host: Control, reset_scroll: bool) -> void:
	if host.active_volume == CodexContract.VOLUME_ALMANAC:
		host._refresh_almanac_view(reset_scroll)
		return
	var playable_visible  := 0
	for id in host.playable_order.get(host.active_volume, []):
		var card: Button = host.cards.get(id)
		if card == null:
			continue
		var show  = _matches_entry(host, String(id))
		card.visible = show
		if show:
			playable_visible += 1

	var upcoming_ids: Array = host.upcoming_order.get(host.active_volume, [])
	var upcoming_matched  := 0
	var show_upcoming_cards  = host.rumors_expanded
	for id in upcoming_ids:
		var card: Button = host.cards.get(id)
		if card == null:
			continue
		var matched  = _matches_entry(host, String(id))
		if matched:
			upcoming_matched += 1
		card.visible = show_upcoming_cards and matched

	host.upcoming_section.visible = upcoming_matched > 0
	host.upcoming_grid.visible = show_upcoming_cards and upcoming_matched > 0
	if host.upcoming_toggle_btn != null:
		var prefix  := GameText.codex_ui("codex_volume_presenter.apply_filters.prefix") if host.active_volume == CodexContract.VOLUME_MONSTERS else GameText.codex_ui("codex_volume_presenter.apply_filters")
		host.upcoming_toggle_btn.text = "%s · %d %s" % [prefix, upcoming_matched, "▴" if host.upcoming_grid.visible else "▾"]

	var total_visible  := playable_visible + (upcoming_matched if host.upcoming_grid.visible else 0)
	host.empty_box.visible = total_visible == 0
	if reset_scroll and host.gallery_scroll != null:
		host.gallery_scroll.scroll_vertical = 0
	_refresh_page_counter(host)


static func _current_order(host: Control) -> Array[String]:
	var order: Array[String] = []
	for id in host.playable_order.get(host.active_volume, []):
		var card: Button = host.cards.get(id)
		if card != null and card.visible:
			order.append(String(id))
	if host.upcoming_grid != null and host.upcoming_grid.visible:
		for id in host.upcoming_order.get(host.active_volume, []):
			var card: Button = host.cards.get(id)
			if card != null and card.visible:
				order.append(String(id))
	if order.is_empty():
		for id in host.playable_order.get(host.active_volume, []):
			order.append(String(id))
	return order


static func _refresh_page_counter(host: Control) -> void:
	if host.detail_page_label == null or host.active_detail_id.is_empty():
		return
	var order  = _current_order(host)
	var idx  = order.find(host.active_detail_id)
	var total  := maxi(1, order.size())
	var cur  = idx + 1 if idx >= 0 else 1
	host.detail_page_label.text = "%02d / %02d" % [cur, total]
	host.detail_prev_btn.disabled = total <= 1
	host.detail_next_btn.disabled = total <= 1
