extends RefCounted
## 异闻图鉴 3.0 专项测试：模型、三级解锁、v6→v9 迁移、功绩阁成就联动、博物标本木匣 UI 与跨页联动。
const Data = preload("res://scripts/models/game_data.gd")
const Model = preload("res://scripts/models/game_model.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const Codex = preload("res://scripts/models/codex.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Provider = preload("res://scripts/models/expedition_provider.gd")
const ExpeditionController = preload("res://scripts/controllers/expedition_controller.gd")
const Game = preload("res://scenes/ui/game_view.tscn")

func run(tree: SceneTree, check: Callable) -> void:
	_test_model_and_migration(check)
	await _test_ui_and_links(tree, check)


func _test_model_and_migration(check: Callable) -> void:
	var playable_monsters := Codex.playable_monster_ids()
	var bosses := Codex.boss_monster_ids()
	var playable_humans := Codex.playable_human_ids()
	check.call(playable_monsters.size() == 14 and bosses.size() == 10 and playable_humans.size() == 6,
		"codex: catalog counts 14 playable monsters (10 bosses) and 6 playable humans")

	var model := Model.new()
	var snap := model.codex_snapshot()
	check.call(int(snap.monsters_seen) == 0 and int(snap.monsters_defeated) == 0 and int(snap.monsters_total) == 14,
		"codex: fresh campaign starts with 0/14 monsters seen or defeated")
	check.call(int(snap.humans_recruited) == 3 and int(snap.humans_total) == 6 and int(snap.unread_count) == 0,
		"codex: starter roster members are recorded as recruited without spurious unread dots")

	var target := "Monsters/Swamp/Infiltrator"
	var newly_seen := model.record_codex_encounter([target])
	check.call(newly_seen == [target] and model.record_codex_encounter([target]).is_empty(),
		"codex: first encounter marks monster seen once")
	snap = model.codex_snapshot()
	check.call(bool(snap.monsters[target].seen) and not bool(snap.monsters[target].defeated) and bool(snap.monsters[target].unread),
		"codex: encountered monster is seen, not yet defeated, and flagged unread")

	var newly_defeated := model.record_codex_defeat([target, target])
	check.call(newly_defeated == [target], "codex: first kill reports one newly defeated monster")
	snap = model.codex_snapshot()
	check.call(bool(snap.monsters[target].defeated) and int(snap.monsters[target].kills) == 2 and int(snap.monsters_defeated) == 1,
		"codex: defeat accumulates kills cleanly")

	var read_ok := model.execute("codex_read", "monsters@" + target)
	check.call(bool(read_ok.ok) and int(model.codex_snapshot().unread_count) == 0 and int(model.codex_snapshot().attention_count) == 0,
		"codex: reading an entry clears its unread stamp and top-bar attention count completely")

	model.record_codex_defeat(playable_monsters)
	check.call(model.state.achievements.has("codex_half") and model.state.achievements.has("codex_complete") and model.state.achievements.has("codex_boss_hunter"),
		"codex: defeating all 14 monsters and 10 bosses unlocks the codex achievements in the hall")

	var legacy_v6 := Data.starting_state()
	legacy_v6.version = 6
	legacy_v6.erase("codex")
	legacy_v6.cleared = [Expedition.stage_id_at(0), Expedition.stage_id_at(4)]
	var migrated := SaveStore.validate(legacy_v6)
	check.call(not migrated.is_empty() and int(migrated.version) == SaveStore.CURRENT_VERSION,
		"codex: v6 save migrates cleanly to current version")
	check.call(bool(migrated.codex.monsters.get("Monsters/Swamp/Infiltrator", {}).get("defeated", false))
		and bool(migrated.codex.monsters.get("Monsters/Swamp/FungalGiant", {}).get("defeated", false)),
		"codex: v6 migration backfills defeated monsters and region bosses from cleared stages")
	var corrupt := Data.starting_state()
	corrupt.codex.claimed_milestones = ["nonexistent_milestone"]
	check.call(SaveStore.validate(corrupt).is_empty(),
		"codex: SaveStore rejects unknown milestone ids in codex state")

	var almanac: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/character_almanac.json"))
	var has_internal := false
	for entry in almanac.values():
		for value in entry.values():
			if str(value).contains("策划设定"):
				has_internal = true
	check.call(almanac.size() == 100 and not has_internal,
		"codex: all 100 almanac entries are polished without internal design prefixes")


func _test_ui_and_links(tree: SceneTree, check: Callable) -> void:
	var game := Game.instantiate()
	tree.root.add_child(game)
	var model := Model.new()
	model.record_codex_encounter(["Monsters/Undead/Scout"])
	model.record_codex_defeat(["Monsters/Swamp/Infiltrator"])
	game.render(model.snapshot())
	await tree.process_frame
	await tree.process_frame

	check.call(game.camp_dock.nav.has("codex") and game.codex_entry == game.camp_dock.nav.codex and game.codex_dot.visible,
		"codex ui: camp top bar exposes the Codex tab with an unread dot")
	check.call(not game.pages.roster.tabs.visible,
		"codex ui: legacy tiny monster toggle inside residence is hidden")

	game._navigate("codex")
	game.management_window.size = Vector2i(1120, 700)
	await tree.process_frame
	await tree.process_frame
	var page = game.codex_page
	check.call(page.visible and not page.is_detail_open() and page.cards.size() == 50
		and page.gallery_grid.get_child_count() == 14 and page.upcoming_grid.get_child_count() == 36
		and page.gallery_grid.columns == 6 and not page.upcoming_grid.visible,
		"codex ui: 1120x700 specimen case opens in 6 columns focusing on 14 playable monsters with rumors folded")
	check.call(page.tally_label.text == "已录 1 / 14" and page.get_node_or_null("MilestoneDrawer") == null,
		"codex ui: header shows pure calligraphic tally without redundant achievement bounty drawer")
	check.call(page.search_toggle_btn.visible and not page.search.visible,
		"codex ui: search starts collapsed to a quiet magnifier icon")
	check.call(not page.lineage_buttons.has("Abyssal") and not page.lineage_buttons.has("Clockwork"),
		"codex ui: rumor-only empty lineages are pruned while rumors are folded")

	page.upcoming_toggle_btn.pressed.emit()
	await tree.process_frame
	check.call(page.upcoming_grid.visible and page.lineage_buttons.has("Abyssal") and page.lineage_buttons.has("Clockwork"),
		"codex ui: unfolding rumors reveals upcoming specimen plates and restores all lineages")
	page.upcoming_toggle_btn.pressed.emit()
	await tree.process_frame
	check.call(not page.upcoming_grid.visible and not page.lineage_buttons.has("Abyssal"),
		"codex ui: re-folding rumors restores focused playable gallery and pruned lineages")

	var unseen_card = page.cards["Monsters/Swamp/FungalGiant"]
	var defeated_card = page.cards["Monsters/Swamp/Infiltrator"]
	check.call(unseen_card.habitat_rect.texture != null and unseen_card.actor.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and unseen_card.caption.text == "未识" and unseen_card.is_boss_entry and not unseen_card.state_tag.visible,
		"codex ui: unseen boss specimen plate renders clean NEAREST silhouette with subtle gold diamond and quiet 未识 label")
	check.call(defeated_card.caption.text == "潜伏者" and defeated_card.unread_stamp.visible and not defeated_card.state_tag.visible
		and (defeated_card.paper.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top == 0,
		"codex ui: collected regular specimen plate is borderless, omits redundant badges, and keeps centered title")

	var read_events: Array = []
	game.action_requested.connect(func(action: String, id: String): read_events.append([action, id]))
	page.open_entry("monsters", "Monsters/Swamp/FungalGiant")
	await tree.process_frame
	await tree.process_frame
	check.call(page.is_detail_open() and page.gallery_scroll.visible and page.gallery_grid.columns == 4
		and not page.action_bar.visible and page.detail_name.text == "未识首领"
		and page.detail_sealed_label.visible and not page.detail_stats_block.visible
		and page.detail_page_label.text == "05 / 14",
		"codex ui: opening unseen monster slides out drawer alongside 4-col gallery with calm silhouette and concise clue")

	page.open_entry("monsters", "Monsters/Undead/Scout")
	await tree.process_frame
	check.call(page.action_bar.visible
		and page.detail_stats_block.visible and page.detail_stat_values.hp.text != "—" and page.detail_sealed_label.visible,
		"codex ui: seen-only monster reveals pixel habitat, action chips and unboxed stats while sealing lore")

	page.open_entry("monsters", "Monsters/Swamp/Infiltrator")
	await tree.process_frame
	check.call(page.detail_skill_box.visible and page.detail_story_box.visible and not page.detail_sealed_label.visible
		and page.action_chips.size() >= 2 and page.action_chips.size() <= 3,
		"codex ui: defeated monster unlocks unboxed editorial lore and at most 3 core action wood-chips")
	page._trigger_stage_demo()
	check.call(page.stage_actor.action != &"idle",
		"codex ui: tapping the showcase stage triggers the creature's combat action directly")
	page._cycle_speed()
	check.call(page.speed_cycle_btn.text == "2×" and is_equal_approx(page.stage_actor.actor.speed_scale, 2.0),
		"codex ui: compact speed chip cycles playback speed cleanly")
	var before_step: String = page.active_detail_id
	page._step_detail(1)
	check.call(page.active_detail_id != before_step and page.is_detail_open(),
		"codex ui: stepping to the next entry updates the slide-out inspection tray smoothly")
	check.call(read_events.any(func(item): return item[0] == "codex_read" and item[1] == "monsters@Monsters/Swamp/Infiltrator"),
		"codex ui: opening an unread entry emits a codex_read intent")

	check.call(page.handle_escape() and not page.is_detail_open(),
		"codex ui: Escape closes gallery-opened inspection tray cleanly")
	await tree.process_frame
	check.call(page.gallery_grid.columns == 6,
		"codex ui: closing inspection tray restores full 6-column specimen case")

	page.missing_toggle.button_pressed = true
	check.call(not page.cards["Monsters/Swamp/Infiltrator"].visible and not page.upcoming_section.visible and page.cards["Monsters/Undead/Scout"].visible,
		"codex ui: missing-only toggle hides collected entries and upcoming rumors")
	page.missing_toggle.button_pressed = false
	page.search_toggle_btn.pressed.emit()
	await tree.process_frame
	check.call(page.search.visible and not page.search_toggle_btn.visible,
		"codex ui: clicking magnifier expands recessed search slot")
	page.search.text = "哀恸"
	page.search.text_changed.emit("哀恸")
	check.call(not page.cards["Monsters/Undead/Banshee"].visible,
		"codex ui: search does not leak unseen monster names before encounter")
	page.search.text = "潜伏"
	page.search.text_changed.emit("潜伏")
	check.call(page.cards["Monsters/Swamp/Infiltrator"].visible,
		"codex ui: search finds discovered monsters by Chinese name")
	check.call(page.handle_escape() and page.search.text.is_empty() and not page.search.visible and page.search_toggle_btn.visible,
		"codex ui: Escape clears active search and collapses it back into the quiet magnifier")
	page._select_volume("humans", true)
	await tree.process_frame
	check.call(page.cards.size() == 50 and page.tally_label.text == "已录 3 / 6" and not page.upcoming_grid.visible,
		"codex ui: Humans volume displays 6 real heroes cleanly with 44 rumors folded and tally 3 / 6")

	game._navigate("roster")
	game._select_hero("knight")
	await tree.process_frame
	check.call(game.roster_lore_button.is_visible_in_tree(),
		"codex ui: residence overview provides a lore jump button to the human codex")
	game.roster_lore_button.pressed.emit()
	await tree.process_frame
	check.call(game.active_page == "codex" and page.active_volume == "humans" and page.active_detail_id == "Humans/Knight/Bulwark"
		and page.origin_back_btn.visible and page.origin_back_btn.text == "返回居所",
		"codex ui: residence lore shortcut opens matching hero tray with direct return-to-residence button")
	page.handle_escape()
	await tree.process_frame
	check.call(game.active_page == "codex" and not page.is_detail_open(),
		"codex ui: first Escape closes the inspection tray gracefully")
	page.handle_escape()
	await tree.process_frame
	check.call(game.active_page == "roster",
		"codex ui: second Escape returns straight to residence via smart origin")

	var provider := Provider.new(model)
	var controller := ExpeditionController.new(game.expedition, game.floating_status)
	controller.bind_provider(provider)
	game._navigate("expedition")
	game.management_window.size = Vector2i(1120, 700)
	provider.request_stage(Expedition.stage_id_at(0))
	await tree.process_frame
	await tree.process_frame
	check.call(game.expedition.enemy_preview_row.visible and game.expedition.enemy_preview_row.get_child_count() >= 2,
		"codex ui: expedition war-letter briefing displays clickable pixel enemy icons")
	var first_enemy_btn: Button = game.expedition.enemy_preview_row.get_child(1)
	first_enemy_btn.pressed.emit()
	await tree.process_frame
	check.call(game.active_page == "codex" and page.active_volume == "monsters" and page.is_detail_open()
		and page.origin_back_btn.visible and page.origin_back_btn.text == "返回远征",
		"codex ui: clicking an expedition enemy icon jumps to monster tray with direct return-to-expedition")
	page.origin_back_btn.pressed.emit()
	await tree.process_frame
	check.call(game.active_page == "expedition",
		"codex ui: clicking return-to-expedition navigates straight back to the expedition map")

	game._navigate("expedition")
	game.expedition.set_battle({"map": Expedition.map_of(0), "waves": 1, "wave": 0, "units": [], "elapsed": 10.0,
		"settlement": {"won": true, "gold": 10, "wood": 5, "metals": 0, "first_clear": true, "has_next": true,
			"codex_new": [{"id": "Monsters/Undead/Scout", "name": "斥候", "kind": "defeated"}]}})
	game.expedition.focus_team(0)
	await tree.process_frame
	check.call(game.expedition.battle_layer.settle_codex_button.visible
		and game.expedition.battle_layer.settle_codex_button.text.contains("斥候"),
		"codex ui: battle settlement displays newly recorded codex monsters")
	game.expedition.battle_layer.settle_codex_button.pressed.emit()
	await tree.process_frame
	check.call(game.active_page == "codex" and page.active_detail_id == "Monsters/Undead/Scout",
		"codex ui: clicking the settlement codex notice opens that monster's inspection tray")
	controller.unbind_provider()

	page.close_detail()
	await tree.process_frame
	check.call(page.gallery_scroll.get_h_scroll_bar().max_value <= page.gallery_scroll.get_h_scroll_bar().page,
		"codex ui: 1120x700 specimen case stays cleanly within viewport width without horizontal overflow")
	game.refs.motion.set_pressed(true)
	check.call(not page.motion_enabled, "codex ui: reduce motion preference propagates to codex page")

	game.queue_free()
	await tree.process_frame
