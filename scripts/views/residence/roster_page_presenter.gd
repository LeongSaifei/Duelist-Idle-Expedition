class_name RosterPagePresenter
extends RefCounted
## Roster grid filtering/sorting, Residence Hall partitioning, hero detail sheet, and gear growth presenter.
## Stateless collaborator operating on ResidencePage (zero RefCounted back-references).

const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")


static func card_state(member_id: String, data: Dictionary, owned: bool) -> String:
	if owned:
		return ""
	if member_id.is_empty() or data.is_empty():
		return "unimplemented"
	if not bool(data.get("unlocked", true)):
		return "locked"
	return ""


static func team_label_of(presentation: Dictionary, id: String) -> String:
	for row in presentation.get("teams", []):
		if Array(row.get("ids", [])).has(id):
			return str(row.get("label", ""))
	if presentation.get("party", []).has(id):
		return Glossary.team_name(0)
	return ""


static func card_status(presentation: Dictionary, state: String, data: Dictionary) -> String:
	match state:
		"unimplemented":
			return GameText.residence_ui("roster_page_presenter.card_status")
		"locked":
			return GameText.residence_ui("roster_page_presenter.card_status_2")
		_:
			if bool(data.get("owned", false)):
				var team_label := team_label_of(presentation, str(data.hero.id))
				return "Lv.%d%s" % [int(data.member.level),
					(" · " + team_label) if not team_label.is_empty() else ""]
			return GameText.residence_ui("roster_page_presenter.card_status_3") if not data.is_empty() else ""


static func card_hint(state: String, data: Dictionary) -> String:
	match state:
		"unimplemented":
			return CopyCatalog.HELP["unimplemented_preview"]
		"locked":
			return String(data.get("unlock_text", GameText.residence_ui("roster_page_presenter.card_hint")))
		_:
			return ""


static func bind_availability(button: Button, reason: Control, result: Dictionary) -> void:
	button.disabled = not result.ok
	button.tooltip_text = str(result.reason)
	reason.text = str(result.reason)


static func refresh_roster(view: Control) -> void:
	var refs: Dictionary = view.refs
	if not refs.has("search"):
		return
	var presentation: Dictionary = view.presentation
	var count := 0
	var query: String = refs.search.text.strip_edges().to_lower()
	for visual_id in view.roster_cards:
		var member_id := str(view.visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var button: Button = view.roster_cards[visual_id]
		var title: String = view.character_library.title(visual_id)
		var group: String = view.character_library.group_title(visual_id)
		var state := card_state(member_id, data, owned)
		button.caption.text = title
		button.set_status(card_status(presentation, state, data))
		button.member_id = member_id
		button.owned = owned
		button.preview.modulate = view.LOCKED_TINT if not state.is_empty() else Color.WHITE
		button.cover.modulate = button.preview.modulate
		if not member_id.is_empty():
			var row: Dictionary = data.get("hero", {})
			button.tooltip_text = GameText.tooltips("roster_page_presenter.button.format") % [
				String(row.get("name", title)),
				String(row.get("job", "")),
				String(row.get("detail", "")),
				"" if state.is_empty() else "\n" + card_hint(state, data),
			]
		else:
			button.tooltip_text = GameText.tooltips("roster.member") % [title, group, view.character_library.entries[visual_id].name]
		button.set_pressed_no_signal(view.selected_visual == visual_id)
		var haystack: String = title + group + str(visual_id)
		if not member_id.is_empty():
			var hero_search: Dictionary = data.get("hero", {})
			haystack += String(hero_search.get("name", "")) + String(hero_search.get("job", ""))
		var matches: bool = query.is_empty() or haystack.to_lower().contains(query)
		button.visible = matches and (view.roster_filter == 0 or (owned and (
			view.roster_filter == 1 or view._member_team(member_id) < 0)))
		if button.visible:
			count += 1

	var buckets := [[], [], []]
	for visual_id in view.roster_cards:
		var member_id := str(view.visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var tier := 0 if owned else (1 if not member_id.is_empty() else 2)
		buckets[tier].append(view.roster_cards[visual_id])
	var slot_index := 0
	for bucket in buckets:
		for card in bucket:
			if card.get_index() != slot_index:
				refs.roster_grid.move_child(card, slot_index)
			slot_index += 1

	refs.roster_browser.set_has_results(count > 0)
	refs.selection_empty.visible = count == 0
	refs.roster_empty.visible = false
	refs.roster_empty.text = GameText.residence_ui("roster_page_presenter.refresh_roster.refs_roster_empty_text")
	refs.roster_count.text = GameText.residence_ui("roster_page_presenter.refresh_roster.refs_roster_count_text") % count
	refs.roster_count.tooltip_text = GameText.tooltips("roster_page_presenter.refresh_roster.refs_roster_count") % [count, view.roster_cards.size()]
	refs.roster_count.mouse_filter = Control.MOUSE_FILTER_PASS
	refs.roster_browser.update_page_number(view.selected_visual)

	var hall_owned: Array = []
	var hall_other: Array = []
	for visual_id in view.roster_cards:
		var member_id := str(view.visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var title: String = view.character_library.title(visual_id)
		var group: String = view.character_library.group_title(visual_id)
		var state := card_state(member_id, data, owned)
		var haystack: String = title + group + str(visual_id)
		if not member_id.is_empty():
			var hs: Dictionary = data.get("hero", {})
			haystack += String(hs.get("name", "")) + String(hs.get("job", ""))
		if not query.is_empty() and not haystack.to_lower().contains(query):
			continue
		var entry := {
			"visual_id": str(visual_id),
			"member_id": member_id,
			"name": String(data.get("hero", {}).get("name", title)) if not member_id.is_empty() else title,
			"owned": owned,
			"level": int(data.get("member", {}).get("level", 1)) if owned else 1,
			"state": state,
			"status": card_status(presentation, state, data),
			"sort_rank": 0 if owned else (1 if state.is_empty() else (2 if state == "locked" else 3)),
		}
		if owned:
			hall_owned.append(entry)
		else:
			hall_other.append(entry)
	hall_owned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.sort_rank) < int(b.sort_rank))
	hall_other.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.sort_rank) < int(b.sort_rank))
	var unlocked_fl := int(presentation.get("residence_floors_unlocked", 1))
	var next_fl_camp := int(presentation.get("residence_next_floor_camp", -1))
	view.present_hall(view.character_library, hall_owned, hall_other, view.selected_visual, unlocked_fl, next_fl_camp)
	refs.roster_browser.adapt_layout()


static func keep_selection_visible(view: Control) -> void:
	var first_visible := ""
	for child in view.refs.roster_grid.get_children():
		if not child.visible:
			continue
		for visual_id in view.roster_cards:
			if view.roster_cards[visual_id] == child:
				first_visible = str(visual_id)
				break
		if not first_visible.is_empty():
			break
	if first_visible.is_empty():
		return
	if view.roster_cards.has(view.selected_visual) and view.roster_cards[view.selected_visual].visible:
		return
	view.selected_visual = first_visible
	if view.visual_members.has(first_visible):
		view.selected_hero = str(view.visual_members[first_visible])
	for id in view.roster_cards:
		view.roster_cards[id].set_pressed_no_signal(id == view.selected_visual)
	refresh_details(view)
	view._refresh_talent()
	refresh_equipment(view)


static func refresh_details(view: Control) -> void:
	if not view.character_library.entries.has(view.selected_visual):
		return
	var refs: Dictionary = view.refs
	var presentation: Dictionary = view.presentation
	refs.roster_browser.show_character(view.character_library, view.selected_visual)
	refs.training_title.text = GameText.residence_ui("roster_page_presenter.refresh_details.refs_training_title_text")
	refs.hero_portrait.modulate = Color.WHITE
	if not view.visual_members.has(view.selected_visual):
		refs.upgrade.icon = null
		refs.hero_name.text = view.character_library.title(view.selected_visual)
		refs.hero_role.text = GameText.residence_ui("roster_page_presenter.refresh_details.refs_hero_role_text") % view.character_library.group_title(view.selected_visual)
		refs.roster_browser.level_badge.hide()
		for value in refs.stat_values.values():
			value.text = "—"
		var unimpl_skill_hdr: Label = refs.roster_browser.journal_view.content.get_node_or_null("SkillHeading")
		if unimpl_skill_hdr != null:
			unimpl_skill_hdr.text = GameText.residence_ui("roster_page_presenter.refresh_details.unimpl_skill_hdr_text")
		refs.hero_skill.set_description("—")
		refs.member_status.text = GameText.residence_ui("roster_page_presenter.card_status")
		refs.upgrade_preview.text = ""
		refs.hero_reason.text = GameText.residence_ui("roster_page_presenter.refresh_details.refs_hero_reason_text")
		refs.upgrade.text = GameText.residence_ui("roster_page_presenter.refresh_details.refs_upgrade_text")
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = CopyCatalog.HELP["unimplemented_preview"]
		return
	view.selected_hero = str(view.visual_members[view.selected_visual])
	var data: Dictionary = presentation.members[view.selected_hero]
	var hero: Dictionary = data.hero
	var member: Dictionary = data.member
	var owned: bool = data.owned
	refs.upgrade.icon = null
	refs.training_title.text = GameText.residence_ui("roster_page_presenter.refresh_details.refs_training_title_text_2") % int(member.level) if owned else GameText.residence_ui("roster_page_presenter.refresh_details.refs_training_title_text_3")
	var stats: Dictionary = data.stats
	refs.hero_name.text = str(hero.name)
	refs.hero_role.text = CopyFormat.join_meta([Glossary.job_name(Data.archetype_of_member(member)), str(hero.role).replace(" · ", "")])
	refs.roster_browser.level_badge.visible = owned
	refs.roster_browser.level_badge.text = CopyFormat.level(int(member.get("level", 1)))
	for attribute in refs.stat_values:
		refs.stat_values[attribute].text = GameText.residence_ui("roster_page.present_equip_tiles.val_lbl_text_2") % stats[attribute] if attribute == "interval" else str(int(stats[attribute]))
	var team_label := team_label_of(presentation, view.selected_hero)
	refs.member_status.text = (GameText.residence_ui("roster_page_presenter.refresh_details.refs_member_status_text") + team_label) if not team_label.is_empty() else (GameText.residence_ui("roster_page_presenter.refresh_details.refs_member_status_text_2") if owned else GameText.residence_ui("roster_page_presenter.card_status_3"))
	var skill_hdr: Label = refs.roster_browser.journal_view.content.get_node_or_null("SkillHeading")
	if skill_hdr != null and not str(hero.skill).is_empty():
		skill_hdr.text = GameText.residence_ui("roster_page_presenter.refresh_details.skill_hdr_text") % str(hero.skill)
		refs.hero_skill.set_description(str(hero.detail))
	else:
		refs.hero_skill.set_description("%s\n%s" % [hero.skill, hero.detail])
	if not owned and not bool(data.get("unlocked", true)):
		refs.member_status.text = GameText.residence_ui("roster_page_presenter.card_status_2")
		refs.upgrade.text = GameText.residence_ui("roster_page_presenter.card_status_2")
		refs.upgrade.icon = null
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = String(data.unlock_text)
		refs.upgrade_preview.text = ""
		refs.hero_reason.text = "%s · %s" % [String(data.unlock_text), String(data.unlock_hint)]
		return
	var action := "upgrade" if owned else "recruit"
	var available: Dictionary = data.actions[action]
	refs.upgrade.text = GameText.residence_ui("roster_page.present_growth_feedback") % (int(member.level) + 1) if owned else GameText.residence_ui("roster_page_presenter.refresh_details.refs_upgrade_text_2")
	if owned and data.level_at_limit:
		var wall := int(data.get("level_cap", 40))
		var ceiling := int(presentation.get("level_cap_max", 40))
		refs.upgrade.text = GameText.residence_ui("roster_page_presenter.refresh_details.refs_upgrade_text_3") if wall >= ceiling else (GameText.residence_ui("roster_page_presenter.refresh_details") if bool(presentation.get("camp_at_maximum", false)) else GameText.residence_ui("roster_page_presenter.refresh_details_2"))
	refs.upgrade_preview.text = GameText.residence_ui("roster_page_presenter.refresh_details.refs_upgrade_preview_text", true) % view._number(int(available.cost)) if not (owned and data.level_at_limit) else ""
	bind_availability(refs.upgrade, refs.hero_reason, available)


static func refresh_equipment(view: Control) -> void:
	var refs: Dictionary = view.refs
	var presentation: Dictionary = view.presentation
	refs.roster_browser._sync_identity()
	refs.upgrade_preview.set_value(refs.upgrade_preview.text)
	refs.hero_reason.set_value(refs.hero_reason.text)
	ResourceTooltip.assign(refs.upgrade, GameText.tooltips("upgrade.preview", true) % [
		ResourceTooltip.mark_amounts(refs.hero_reason.source_text), refs.upgrade_preview.source_text])
	var id := str(view.visual_members.get(view.selected_visual, ""))
	var data: Dictionary = presentation.members.get(id, {})
	refs.gear_panel.visible = bool(data.get("owned", false))
	if not refs.gear_panel.visible:
		refs.forge.disabled = true
		refs.roster_browser.present_growth(data, int(presentation.get("gold", 0)), bool(presentation.get("camp_at_maximum", false)))
		return
	refs.gear_title.text = GameText.residence_ui("roster_page.present_growth.equipment_readout_text_2") % CopyFormat.level(int(data.member.gear))
	var offer: Dictionary = data.actions.forge
	if not data.gear_at_limit:
		refs.forge_preview.text = GameText.residence_ui("roster_page_presenter.refresh_equipment.refs_forge_preview_text", true) % [
			view._number(int(offer.gold_cost)), CopyFormat.resource_icon(String(data.material)), view._number(int(offer.cost))]
	else:
		refs.forge_preview.text = ""
	refs.forge.text = GameText.residence_ui("roster_page_presenter.refresh_equipment.refs_forge_text") % CopyFormat.level(int(data.member.gear) + 1) if not data.gear_at_limit else GameText.residence_ui("roster_page_presenter.refresh_equipment.refs_forge_text_2")
	bind_availability(refs.forge, refs.forge_reason, offer)
	refs.forge_reason.visible = not data.gear_at_limit and not refs.forge_reason.text.is_empty()
	refs.forge_preview.set_value(refs.forge_preview.text)
	refs.forge_reason.set_value(refs.forge_reason.text)
	refs.roster_browser.present_growth(data, int(presentation.get("gold", 0)), bool(presentation.get("camp_at_maximum", false)))
