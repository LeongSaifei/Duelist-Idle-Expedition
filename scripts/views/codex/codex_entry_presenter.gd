extends RefCounted
## Applies the active entry to the detail folio and character stage.


const Specs = preload("res://scripts/views/codex/codex_page_specs.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")
const CodexCard = preload("res://scripts/views/codex/codex_card.gd")
const Habitat = preload("res://scripts/views/codex/codex_habitat.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
static var STAT_LABELS := Specs.STAT_LABELS
static var CLASS_NAMES := Specs.CLASS_NAMES
const MAX_ACTION_CHIPS = Specs.MAX_ACTION_CHIPS


static func _refresh_detail(host: Control, preserve_stage := false) -> void:
	if host.active_detail_id.is_empty():
		return
	if host.active_volume == "neighbors":
		_refresh_neighbor_detail(host, host.active_detail_id, preserve_stage)
		return
	if not host.library.entries.has(host.active_detail_id):
		return
	if host.stage_npc_portrait != null:
		host.stage_npc_portrait.hide()
	host.stage_actor.show()
	if host.detail_visit_btn != null:
		host.detail_visit_btn.hide()
	var id  = host.active_detail_id
	var state  = host._entry_state(host.active_volume, id)
	var masked  = state == "unseen"
	var detail_key  := "%s|%s|%s" % [host.active_volume, id, state]
	var keep_stage  = preserve_stage and (detail_key == host._rendered_detail_key)
	host._rendered_detail_key = detail_key
	var profile: Dictionary = host.almanac.get(id, {})
	var catalog  := Codex.encounter_catalog()
	var is_monster  = host.active_volume == "monsters"
	var enc_meta: Dictionary = catalog.get(id, {})
	var is_boss  = is_monster and bool(enc_meta.get("boss", false))
	var vol_name  := GameText.codex_ui("codex_page_canvas.build_left_directory.host_volume_title_label_text") if is_monster else GameText.codex_ui("codex_entry_presenter.refresh_detail.vol_name")
	var serial_num  = host._plate_serial_of(host.active_volume, id)
	var cn_num  := CodexCard.format_cn_serial(serial_num)
	var place  = host._concise_place(enc_meta)

	host.detail_serial.text = "%s · %s" % [vol_name, cn_num]
	host._refresh_page_counter()

	var tier  := "unseen" if masked else ("sketch" if state in ["seen", "unrecruited", "locked"] else ("upcoming" if state == "upcoming" else ("boss" if is_boss else "collected")))
	var group  = id.get_slice("/", 1)
	if not keep_stage:
		host.habitat_stage.set_daylight(host.daylight)
		host.habitat_stage.configure(group, not is_monster, masked, state == "upcoming", tier, maxi(0, serial_num - 1))
		var def_act  = host.library.default_action(id)
		var idle_norm_h  = host.library.bounds(id, def_act).size.y / maxf(1.0, host.library.pixel_density(id))
		# 魔物与人物右页舞台严格统一为 2.0x 真实世界像素比例（仅超巨型传闻武者回退 1.5x 防裁顶）
		host.stage_actor.zoom_ratio = 1.0 if is_monster else (1.15 if idle_norm_h <= 90.0 else 1.0)
		host.stage_actor.actor.flip_h = false
		host.stage_actor.set_visual(host.library, id)
		host.stage_actor.arrange()
		host._sync_stage_depth_visual(tier)
		host.stage_actor.modulate = CodexCard.SILHOUETTE_TINT if masked else (CodexCard.SEEN_TINT if state == "seen" else (CodexCard.UPCOMING_TINT if state == "upcoming" else (CodexCard.UNRECRUITED_TINT if state in ["unrecruited", "locked"] else Color.WHITE)))
		host.stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW if masked else Control.CURSOR_POINTING_HAND
		host.stage_frame.tooltip_text = GameText.tooltips("codex_entry_presenter.refresh_detail.host_stage_frame") if masked else GameText.tooltips("codex_entry_presenter.refresh_detail.host_stage_frame_2")
		_rebuild_action_chips(host, id, masked)
		if masked:
			host.stage_actor.play_action(host.library.default_action(id))
			host.stage_actor.set_motion_enabled(false)
			host.habitat_stage.set_motion_enabled(false)

	var group_title  = host.library.group_title(id)
	host.detail_name.text = (GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_name_text") if is_boss else GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_name_text_2")) if masked else host.library.title(id)
	var member_id  := String(host.visual_members.get(id, ""))
	host.detail_roster_btn.visible = (not is_monster) and not member_id.is_empty()

	if is_monster:
		var m_saved: Dictionary = host.codex_data.get("monsters", {}).get(id, {})
		if state == "defeated":
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail") if is_boss else GameText.codex_ui("codex_almanac_catalog.resolve_entries_3"), Color("9e4232") if is_boss else Color("526d4a"), Color("fbf3df"), is_boss)
			var kills  := int(m_saved.get("kills", 0))
			host.detail_sub.text = (GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_sub_text") % [group_title, kills]) if kills > 0 else group_title
		elif state == "seen":
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail_2"), Color("b8833c"), Color("fbf3df"), is_boss)
			host.detail_sub.text = group_title
		elif state == "unseen":
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail") if is_boss else "", Color("8c7448", 0.72), Color("f6eedc"), is_boss)
			host.detail_sub.text = group_title
		else:
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail_3"), Color("8a7c66"), Color("f6eedc"), false)
			host.detail_sub.text = group_title
	else:
		var mdata: Dictionary = host.presentation.get("members", {}).get(member_id, {})
		if state == "recruited" and not mdata.is_empty():
			var lv  := int(mdata.get("member", {}).get("level", 1))
			var gear  := int(mdata.get("member", {}).get("gear", 0))
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail_4"), Color("526d4a"), Color("fbf3df"), false)
			host.detail_sub.text = ("%s  ·  Lv.%d  +%d" % [group_title, lv, gear]) if gear > 0 else ("%s  ·  Lv.%d" % [group_title, lv])
		elif state == "recruited":
			_set_detail_seal(host, GameText.codex_ui("codex_almanac_catalog.resolve_entries_3"), Color("526d4a"), Color("fbf3df"), false)
			host.detail_sub.text = group_title
		elif state == "unrecruited":
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail_5"), Color("b8833c"), Color("fbf3df"), false)
			host.detail_sub.text = group_title
		elif state == "locked" and not mdata.is_empty():
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail_6"), Color("8c7e6a"), Color("f6eedc"), false)
			host.detail_sub.text = "%s  ·  %s" % [group_title, String(mdata.unlock_text)]
		else:
			_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail_3"), Color("8a7c66"), Color("f6eedc"), false)
			host.detail_sub.text = group_title

	# 无框横排 4 列数值条（恢复 4 列魔物/武者标题）
	host.detail_stats_grid.columns = 4
	for key in ["hp", "damage", "attack_interval", "range"]:
		var col_node  = host.detail_stats_grid.get_node_or_null("StatCol_" + key)
		if col_node != null:
			col_node.show()
			(col_node.get_node("Key") as Label).text = String(STAT_LABELS[key])

	var stats  := {}
	var basis_text  := ""
	if not masked:
		if is_monster:
			if not enc_meta.is_empty():
				stats = Expedition.encounter_stats(int(enc_meta.first_stage), int(enc_meta.first_wave), enc_meta.first_enemy, 1.0)
				basis_text = GameText.codex_ui("codex_entry_presenter.refresh_detail.basis_text") % [
					Expedition.stage_name_at(int(enc_meta.first_stage)), int(enc_meta.first_wave) + 1]
			else:
				var archetype  := String(profile.get("reference_class", ""))
				stats = Expedition.Config.classes().get(archetype, {})
				basis_text = GameText.codex_ui("codex_entry_presenter.refresh_detail.basis_text_2") % CLASS_NAMES.get(archetype, GameText.codex_ui("codex_entry_presenter.refresh_detail.basis_text_3"))
		else:
			var mdata: Dictionary = host.presentation.get("members", {}).get(member_id, {})
			if not mdata.is_empty():
				var hstats: Dictionary = mdata.get("stats", {})
				stats = {"hp": hstats.get("hp", 0), "damage": hstats.get("atk", 0),
					"attack_interval": hstats.get("interval", 0), "range": hstats.get("range", 0)}
				basis_text = GameText.codex_ui("codex_entry_presenter.refresh_detail.basis_text_4") if state == "recruited" else GameText.codex_ui("codex_entry_presenter.refresh_detail_7")
			else:
				var archetype := Codex.Data.archetype_for_visual(id)
				if not archetype.is_empty():
					var base := Codex.Data.stats({"id": archetype, "archetype": archetype, "level": 1, "gear": 0})
					stats = {"hp": base.get("hp", 0), "damage": base.get("atk", 0),
						"attack_interval": base.get("interval", 0), "range": base.get("range", 0)}
					basis_text = GameText.codex_ui("codex_entry_presenter.refresh_detail_7")

	var show_stats  = not masked and not stats.is_empty()
	host.detail_stats_block.visible = show_stats
	host.detail_mid_divider.visible = show_stats
	if show_stats:
		host.detail_stats_block.tooltip_text = basis_text
		for key in host.detail_stat_values:
			if not stats.has(key):
				host.detail_stat_values[key].text = "—"
			else:
				var suffix  := "s" if key == "attack_interval" else ""
				host.detail_stat_values[key].text = String.num(snappedf(float(stats[key]), 0.01)).trim_suffix(".0") + suffix

	var lore_unlocked  = (state in ["defeated", "upcoming"]) if is_monster else (state in ["recruited", "upcoming"])
	host.detail_skill_box.visible = lore_unlocked
	host.detail_story_box.visible = lore_unlocked
	host.detail_sealed_label.visible = not lore_unlocked

	if lore_unlocked:
		# 极简双段阅读：一句精炼招式说明（隐藏冗长教学段落，收进悬停提示）+ 一句诗意手记，彻底消除文字墙
		var sname  := String(profile.get("skill_name", "")).strip_edges()
		var sdesc  := String(profile.get("skill", "")).strip_edges()
		host.detail_skill_name.hide()
		host.detail_skill_desc.text = "%s — %s" % [sname, sdesc] if not sname.is_empty() else sdesc
		var adv  := String(profile.get("advice", "")).strip_edges()
		host.detail_skill_box.tooltip_text = (GameText.tooltips("codex_entry_presenter.refresh_detail.host_detail_skill_box") % adv) if not adv.is_empty() else ""
		host.detail_advice.hide()
		var qbar  = host.detail_story_box.get_node_or_null("QuoteBar")
		if qbar != null:
			qbar.show()
		host.detail_story.add_theme_color_override("font_color", Color("645544"))
		host.detail_story.text = "「%s」" % String(profile.get("story", ""))
	else:
		if state == "unseen":
			host.detail_sealed_label.text = GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_sealed_label_text")
		elif state == "seen":
			host.detail_sealed_label.text = GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_sealed_label_text_2")
		else:
			host.detail_sealed_label.text = GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_sealed_label_text_3")
	_refresh_colophon_for_entry(host, is_monster, id, state, enc_meta, member_id)
	if not keep_stage and host.detail_scroll != null:
		host.detail_scroll.scroll_vertical = 0


static func _refresh_neighbor_detail(host: Control, id: String, preserve_stage := false) -> void:
	var npc  := CampNpcs.npc_of(id)
	if npc.is_empty():
		return
	var state  = host._entry_state("neighbors", id)
	var masked  = state != "recruited"
	var ninfo: Dictionary = host.codex_data.get("neighbors", {}).get(id, {})
	var camp_lvl  := int(host.presentation.get("camp", {}).get("level", 1))
	var unlocked  := CampNpcs.is_unlocked(id, camp_lvl)
	var grp  := String(npc.get("group", "町民"))
	var blv  := int(ninfo.get("bond_level", 0))
	var btitle  := String(ninfo.get("bond_title", CampNpcs.bond_title(blv)))
	var serial_num  = host._plate_serial_of("neighbors", id)
	var cn_num  := CodexCard.format_cn_serial(serial_num)

	host.detail_serial.text = GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_serial_text") % [cn_num, grp]
	host._refresh_page_counter()

	var tier  := "unseen" if masked else ("boss" if blv >= 3 else "collected")
	var detail_key  := "neighbors|%s|%s|%s" % [id, state, tier]
	var keep_stage  = preserve_stage and (detail_key == host._rendered_detail_key)
	host._rendered_detail_key = detail_key
	if not keep_stage:
		host.habitat_stage.set_daylight(host.daylight)
		host.habitat_stage.configure(Habitat.neighbor_habitat_key(grp), true, masked, not unlocked, tier, maxi(0, serial_num - 1))
		host.stage_actor.hide()
		if host.stage_npc_portrait != null:
			host.stage_npc_portrait.show()
			host.stage_npc_portrait.set_facing(1)
			host.stage_npc_portrait.configure(id, masked)
			host.stage_npc_portrait.modulate = Color(1.0, 0.94, 0.84, 0.66) if masked else Color.WHITE
			host.stage_npc_portrait.set_motion_enabled(not masked and host.motion_enabled and host.is_visible_in_tree())
		host._sync_stage_depth_visual(tier)
		host.stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW if masked else Control.CURSOR_POINTING_HAND
		host.stage_frame.tooltip_text = GameText.tooltips("codex_entry_presenter.refresh_neighbor_detail.host_stage_frame") if masked else GameText.tooltips("codex_entry_presenter.refresh_neighbor_detail.host_stage_frame_2")
		host.action_bar.visible = false
	host.detail_roster_btn.hide()
	if host.detail_visit_btn != null:
		host.detail_visit_btn.visible = unlocked

	host.detail_name.text = GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_name_text") if masked else String(npc.get("name", ""))
	if not masked:
		_set_detail_seal(host, btitle, UI.GREEN if blv >= 3 else UI.SEAL, Color("fbf3df"), blv >= 3)
		host.detail_sub.text = String(npc.get("title", ""))
	elif not unlocked:
		_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_detail_6"), Color("8c7e6a"), Color("f6eedc"), false)
		host.detail_sub.text = GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_sub_text") % [grp, int(npc.get("unlock_camp", 1))]
	else:
		_set_detail_seal(host, GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail"), Color("b8833c"), Color("fbf3df"), false)
		host.detail_sub.text = GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_sub_text_2") % [grp, String(npc.get("facility_label", GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_sub_text_3")))]

	# 邻里已结识：用统一的细墨线「三栏事实横栏」（常驻 / 偏好 / 情谊）收束所有属性，彻底告别零散红字与重复文案！
	host.detail_stats_block.visible = not masked
	host.detail_mid_divider.visible = not masked
	if not masked:
		host.detail_stats_block.tooltip_text = GameText.tooltips("codex_entry_presenter.refresh_neighbor_detail.host_detail_stats_block")
		host.detail_stats_grid.columns = 3
		var n_cols  := [
			["hp", GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail_2"), String(npc.get("facility_label", GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_sub_text_3")))],
			["damage", GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail_3"), String(npc.get("gift_name", GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail_4")))],
			["attack_interval", GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail_5"), "Lv.%d" % blv],
		]
		for spec in n_cols:
			var col_node  = host.detail_stats_grid.get_node_or_null("StatCol_" + String(spec[0]))
			if col_node != null:
				col_node.show()
				(col_node.get_node("Key") as Label).text = String(spec[1])
				(col_node.get_node("Val") as Label).text = String(spec[2])
		var fourth  = host.detail_stats_grid.get_node_or_null("StatCol_range")
		if fourth != null:
			fourth.hide()

	host.detail_skill_box.visible = not masked
	host.detail_story_box.visible = not masked
	host.detail_sealed_label.visible = masked

	if not masked:
		host.detail_skill_name.hide()
		host.detail_skill_desc.text = String(npc.get("bio", ""))
		var habit  := String(npc.get("habit", "")).strip_edges()
		host.detail_skill_box.tooltip_text = (GameText.tooltips("codex_entry_presenter.refresh_neighbor_detail.host_detail_skill_box") % habit) if not habit.is_empty() else ""
		host.detail_advice.hide()
		var qbar  = host.detail_story_box.get_node_or_null("QuoteBar")
		if blv >= 3:
			if qbar != null:
				qbar.show()
			host.detail_story.add_theme_color_override("font_color", Color("645544"))
			host.detail_story.text = String(npc.get("bond_note", ""))
		else:
			if qbar != null:
				qbar.hide()
			host.detail_story.add_theme_color_override("font_color", Color("9b8e7a"))
			host.detail_story.text = GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_story_text")
	else:
		if not unlocked:
			host.detail_sealed_label.text = GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_sealed_label_text") % int(npc.get("unlock_camp", 1))
		else:
			host.detail_sealed_label.text = GameText.codex_ui("codex_entry_presenter.refresh_neighbor_detail.host_detail_sealed_label_text_2")
	_refresh_colophon_for_neighbor(host, masked, blv, npc)
	if not keep_stage and host.detail_scroll != null:
		host.detail_scroll.scroll_vertical = 0


static func _clear_colophon(host: Control) -> void:
	if host.detail_colophon_row != null:
		for child in host.detail_colophon_row.get_children():
			host.detail_colophon_row.remove_child(child)
			child.queue_free()
	if host.detail_bond_beads != null:
		host.detail_bond_beads.hide()


static func _add_colophon_note(host: Control, text_val: String, accent := false) -> void:
	var lbl  := Label.new()
	lbl.text = text_val
	Typography.apply(lbl, &"section" if accent else &"caption")
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", UI.SEAL if accent else Color("7b6c58"))
	host.detail_colophon_row.add_child(lbl)


static func _refresh_colophon_for_entry(host: Control, is_monster: bool, id: String, state: String, enc_meta: Dictionary, member_id: String) -> void:
	if host.detail_colophon_box == null:
		return
	_clear_colophon(host)
	if is_monster:
		var stages: Array = enc_meta.get("stages", [])
		if stages.is_empty():
			host.detail_colophon_box.hide()
			return
		_add_colophon_note(host, GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry"))
		var shown_regions: Array[int] = []
		var added  := 0
		for st_raw in stages:
			var st_idx  := int(st_raw)
			var reg  := Expedition.region_of(st_idx)
			if shown_regions.has(reg) and stages.size() > 2:
				continue
			shown_regions.append(reg)
			var st_id  := Expedition.stage_id_at(st_idx)
			var reg_name  := String(Codex.Data.REGIONS[reg].name)
			var st_name  := Expedition.stage_name_at(st_idx)
			var btn  := Button.new()
			btn.name = "SightingStage_%d" % st_idx
			btn.text = "「%s」%s →" % [reg_name, st_name]
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.tooltip_text = GameText.tooltips("codex_entry_presenter.refresh_colophon_for_entry.btn")
			Typography.apply(btn, &"caption")
			btn.add_theme_font_size_override("font_size", 11)
			host._apply_ink_tab_skin(btn, true)
			btn.add_theme_color_override("font_color", Color("6f5b46"))
			btn.add_theme_color_override("font_hover_color", UI.SEAL)
			btn.pressed.connect(func():
				host.sound_requested.emit(CodexContract.SOUND_WOOD)
				host.expedition_stage_requested.emit(st_id))
			host.detail_colophon_row.add_child(btn)
			added += 1
			if added >= 2:
				break
		if stages.size() > added:
			_add_colophon_note(host, GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry_2") % stages.size())
		host.detail_colophon_box.show()
		return

	# 人物卷：极简落款（甲队 / 乙队 / 备战席、专精名、突破/觉醒）
	var mdata: Dictionary = host.presentation.get("members", {}).get(member_id, {})
	if mdata.is_empty() or state != "recruited":
		host.detail_colophon_box.hide()
		return
	var team_label  := GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry.team_label")
	var teams: Array = host.presentation.get("teams", host.presentation.get("parties", []))
	var matched_team  := false
	for ti in teams.size():
		var t_row: Dictionary = teams[ti]
		if (t_row.get("ids", []) as Array).has(member_id):
			team_label = String(t_row.get("label", GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry.team_label_2") if ti == 0 else GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry_3")))
			matched_team = true
			break
	if not matched_team and (host.presentation.get("party", []) as Array).has(member_id):
		team_label = GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry.team_label_2")
	_add_colophon_note(host, team_label, team_label != "备战席")
	var member_dict: Dictionary = mdata.get("member", {})
	var spec_id  := String(member_dict.get("spec", ""))
	if not spec_id.is_empty():
		var arch  := String(member_dict.get("archetype", member_id))
		var spec_info  := Codex.Data.spec_of(arch, spec_id)
		var spec_name  := String(spec_info.get("name", spec_id))
		_add_colophon_note(host, spec_name, true)
	if bool(member_dict.get("awakened", false)):
		_add_colophon_note(host, GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry_4"), true)
	elif bool(member_dict.get("broken", false)):
		_add_colophon_note(host, GameText.codex_ui("codex_entry_presenter.refresh_colophon_for_entry_5"))
	host.detail_colophon_box.show()


static func _refresh_colophon_for_neighbor(host: Control, masked: bool, bond_lv: int, npc: Dictionary) -> void:
	if host.detail_colophon_box == null:
		return
	_clear_colophon(host)
	host._hover_bond_idx = -1
	if masked:
		host.detail_colophon_box.hide()
		return
	host._bond_beads_level = clampi(bond_lv, 0, 5)
	if host.detail_bond_beads != null:
		host.detail_bond_beads.tooltip_text = GameText.tooltips("codex_entry_presenter.refresh_colophon_for_neighbor.host_detail_bond_beads") % [host._bond_beads_level, String(npc.get("gift_name", GameText.tooltips("codex_entry_presenter.refresh_colophon_for_neighbor.host_detail_bond_beads_2")))]
		host.detail_bond_beads.show()
		host.detail_bond_beads.queue_redraw()
	host.detail_colophon_box.show()


static func _set_detail_seal(host: Control, text: String, bg: Color, fg := Color("fbf3df"), gold := false) -> void:
	host._detail_seal_text = text
	host._detail_seal_bg = bg
	host._detail_seal_fg = fg
	host._detail_seal_gold = gold
	if host.detail_seal_badge != null:
		host.detail_seal_badge.visible = not text.is_empty()
		if host.detail_seal_badge.visible:
			if text.length() == 4:
				host.detail_seal_badge.custom_minimum_size = Vector2(26.0, 26.0)
			else:
				var f  := Typography.SECTION
				var tw  := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				host.detail_seal_badge.custom_minimum_size = Vector2(maxf(26.0, tw + 10.0), 24.0)
		host.detail_seal_badge.queue_redraw()


static func _rebuild_action_chips(host: Control, id: String, masked: bool) -> void:
	for child in host.action_chips_box.get_children():
		host.action_chips_box.remove_child(child)
		child.queue_free()
	host.action_chips.clear()
	host._stage_cycle_actions.clear()
	host._stage_cycle_cursor = 0
	host.action_bar.visible = not masked
	if masked or not host.library.entries.has(id):
		return

	var avail: Array[String] = []
	for entry in host.library.entries[id].animations:
		avail.append(String(entry.name))
	var def_act  := String(host.library.default_action(id))
	var sig_act  = host._signature_action_name(id)

	var chosen: Array[String] = []
	if not def_act.is_empty() and avail.has(def_act):
		chosen.append(def_act)
	if not sig_act.is_empty() and avail.has(sig_act) and not chosen.has(sig_act):
		chosen.append(sig_act)
	for candidate in ["attack", "attack1", "attack2", "cast", "roll_attack", "transform", "walk", "run", "death"]:
		if chosen.size() >= MAX_ACTION_CHIPS:
			break
		if avail.has(candidate) and not chosen.has(candidate):
			chosen.append(candidate)
	if chosen.size() < MAX_ACTION_CHIPS:
		for candidate in avail:
			if chosen.size() >= MAX_ACTION_CHIPS:
				break
			if not chosen.has(candidate):
				chosen.append(candidate)

	for act in chosen:
		if act != def_act:
			host._stage_cycle_actions.append(act)
	if host._stage_cycle_actions.is_empty() and not chosen.is_empty():
		host._stage_cycle_actions.append(chosen[0])

	for act in chosen:
		var is_sig  = (act == sig_act and act != def_act)
		var btn  := Button.new()
		btn.name = "ActionChip_" + act
		var base_label  := String(Library.ACTIONS.get(act, act))
		btn.text = base_label
		btn.toggle_mode = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if is_sig:
			btn.tooltip_text = GameText.tooltips("codex_entry_presenter.rebuild_action_chips.btn")
		Typography.apply(btn, &"section")
		btn.add_theme_font_size_override("font_size", 12)
		host._apply_ink_tab_skin(btn, true, true)
		if is_sig:
			btn.add_theme_color_override("font_color", UI.SEAL)
		btn.pressed.connect(func():
			var is_boss  = host.active_volume == "monsters" and bool(Codex.encounter_catalog().get(host.active_detail_id, {}).get("boss", false))
			var one_shot  = host._is_one_shot_demo(act)
			host.sound_requested.emit(host._demo_sound_for_action(act, is_boss))
			if one_shot:
				host.habitat_stage.pulse_signature()
			host._play_stage_action(act, one_shot)
			host._animate_brush_stroke(btn))
		host.action_chips_box.add_child(btn)
		host.action_chips[act] = btn

	host._play_stage_action(def_act if not def_act.is_empty() else (chosen[0] if not chosen.is_empty() else "idle"), false)
