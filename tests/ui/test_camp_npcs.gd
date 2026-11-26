extends RefCounted
## 营地邻里（NPC）专项测试：10 位人物与灵伴、情谊互动、天象情境对白、4 枚成就、图鉴「邻里卷」、v9→v10 存档迁移与桌面/本阵交互。
const Data = preload("res://scripts/models/game_data.gd")
const Model = preload("res://scripts/models/game_model.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Game = preload("res://scenes/ui/game_view.tscn")


func run(tree: SceneTree, check: Callable) -> void:
	_test_model_achievements_and_save(check)
	await _test_ui_and_codex_flow(tree, check)


func _test_model_achievements_and_save(check: Callable) -> void:
	check.call(CampNpcs.NPCS.size() == 10 and Codex.VOLUMES.size() == 3,
		"npc: catalog defines 10 named camp NPCs & pets and registers 3 Codex volumes")

	var model := Model.new()
	model.state.gold = 2000
	model.state.wood = 500
	model.state.materials = {"iron": 50, "hide": 50, "dust": 50, "ash": 50, "amber": 50}

	# Lv.1 lock check: Lv.6 tea_maiden_hotaru & Lv.12 monk_genkai are locked until camp expands
	check.call(not bool(model.availability("npc_interact", "tea_maiden_hotaru@talk").ok)
		and not bool(model.availability("npc_interact", "monk_genkai@talk").ok),
		"npc: higher-tier camp NPCs require camp Lv.6 / Lv.12 before interaction")

	# First greeting: grants bond, daily token reward, records into Codex 邻里卷 & unlocks npc_first_greet
	var gold_before := int(model.state.gold)
	var talk1 := model.execute("npc_interact", "innkeeper_osuzu@talk")
	check.call(bool(talk1.ok) and bool(talk1.newly_met) and int(talk1.bond) == 12
		and int(model.state.gold) == gold_before + 15
		and model.state.achievements.has("npc_first_greet")
		and int(model.codex_snapshot().neighbors_met) == 1,
		"npc: first greeting records NPC in Codex 邻里卷, awards daily token and unlocks npc_first_greet")

	# Story locked until Bond Lv.1 (>= 20), unlocks right after gift or 2nd talk
	check.call(not bool(model.availability("npc_interact", "innkeeper_osuzu@story").ok),
		"npc: folklore story interaction stays gated until Bond Lv.1 初识")
	var wood_before := int(model.state.wood)
	var gift1 := model.execute("npc_interact", "innkeeper_osuzu@gift")
	check.call(bool(gift1.ok) and int(model.state.wood) == wood_before - 15 and int(gift1.bond_level) >= 1
		and bool(model.availability("npc_interact", "innkeeper_osuzu@story").ok),
		"npc: gifting preferred resource consumes exact cost, raises bond to Lv.1 and unlocks story interaction")
	var story1 := model.execute("npc_interact", "innkeeper_osuzu@story")
	check.call(bool(story1.ok) and int(story1.bond) == 65 and int(story1.bond_level) == 2,
		"npc: story interaction raises bond smoothly into Lv.2 熟络")

	# Contextual weather / phenomena dialogues adapt dynamically
	var rb_line := CampNpcs.contextual_line("child_komame", {"weather_mode": "clear", "phenomenon": "rainbow"}, "talk")
	var rain_line := CampNpcs.contextual_line("innkeeper_osuzu", {"weather_mode": "rain", "phenomenon": ""}, "talk")
	check.call(rb_line.contains("彩虹") and rain_line.contains("雨"),
		"npc: contextual dialogue adapts to camp weather and special phenomena")

	# Pet secret achievement: raise both Mikan (cat) & Kohaku (Shiba) to Lv.3 知交 (>= 100 bond)
	for _i in 3:
		model.execute("npc_interact", "pet_mikan@gift")
		model.execute("npc_interact", "pet_kohaku@gift")
	check.call(model.state.achievements.has("npc_pet_whisperer"),
		"npc: raising both ginger cat Mikan and Shiba Kohaku to Bond Lv.3 unlocks secret npc_pet_whisperer")

	# Expand camp to Lv.12 and meet all 10 NPCs + push one to Lv.5 营地挚友 -> unlocks npc_meet_all, npc_best_friend & Codex milestones
	model.state.camp = 12
	for id in CampNpcs.all_ids():
		model.execute("npc_interact", id + "@talk")
	for _j in 8:
		model.execute("npc_interact", "innkeeper_osuzu@gift")
	var csnap := model.codex_snapshot()
	check.call(int(csnap.neighbors_met) == 10
		and model.state.achievements.has("npc_meet_all")
		and model.state.achievements.has("npc_best_friend"),
		"npc: meeting all 10 neighbors and reaching Lv.5 bond unlocks npc_meet_all and npc_best_friend")
	var m_claim := model.execute("claim_codex_milestone", "codex_n_10")
	check.call(bool(m_claim.ok), "npc: Codex 邻里卷 milestone codex_n_10 can be claimed once all 10 neighbors are met")

	# Save v9 -> v10 migration & tamper rejection
	var v9 := Data.starting_state()
	v9.version = 9
	v9.erase("npc_bonds")
	v9.codex.erase("neighbors")
	var migrated := SaveStore.validate(v9)
	check.call(not migrated.is_empty() and int(migrated.version) == SaveStore.CURRENT_VERSION and migrated.has("npc_bonds"),
		"npc: v9 save migrates cleanly to v10 with npc_bonds and codex.neighbors")
	var roundtrip := SaveStore.validate(model.export_state())
	check.call(not roundtrip.is_empty() and CampNpcs.met_count(roundtrip) == 10,
		"npc: v10 npc_bonds and codex.neighbors survive SaveStore round-trip")
	var bad_npc := Data.starting_state()
	bad_npc.npc_bonds.entries["ghost_npc"] = {"met": true, "bond": 10, "talks": 1, "gifts": 0, "stories": 0}
	check.call(SaveStore.validate(bad_npc).is_empty(),
		"npc: SaveStore rejects unknown NPC ids in npc_bonds")


func _test_ui_and_codex_flow(tree: SceneTree, check: Callable) -> void:
	var game := Game.instantiate()
	tree.root.add_child(game)
	var model := Model.new()
	model.state.gold = 500
	model.state.wood = 200
	model.execute("npc_interact", "innkeeper_osuzu@talk")
	model.execute("npc_interact", "pet_mikan@talk")
	game.render(model.snapshot())
	game.management_window.size = Vector2i(1120, 700)
	await tree.process_frame
	await tree.process_frame

	# 1. CampVillagers picking & speech bubble (preserving MOUSE_FILTER_IGNORE!)
	var v = game.camp_dock.villagers
	game.camp_dock.calendar.season_override = 0
	game.camp_dock.calendar.weather_override = 0
	game.camp_dock.calendar.overrides = {"wind": 10, "direction": 1, "temperature": 18}
	game.camp_dock.preview_clock(11 * 60)
	game.camp_dock.refresh_environment()
	game.camp_dock.weather.settle(0)
	game.camp_dock.arrange()
	game.camp_dock._sync_daylight()
	v.snap_to_environment()
	var cat_pos: Vector2 = Vector2(v.pets[0].pos)
	var picked: String = v.pick_npc_at(cat_pos)
	check.call(picked == "pet_mikan" and v.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"npc ui: CampVillagers resolves clicked named NPC/pet while keeping MOUSE_FILTER_IGNORE")
	v.show_speech_bubble("pet_mikan", "喵呜～", true)
	check.call(v.speech_bubbles.size() == 1, "npc ui: speech bubble mounts cleanly above interacted villager/pet")

	# 2. Clicking NPC on desktop dock opens 本阵 -> 邻里 focused on that NPC
	game.camp_dock.npc_clicked.emit("pet_mikan")
	await tree.process_frame
	check.call(game.active_page == "camp" and game.pages.camp.active_drawer == "neighbors"
		and game.pages.camp.neighbors_panel.visible
		and game.pages.camp.neighbors_panel.selected_npc_id == "pet_mikan",
		"npc ui: clicking a camp strip NPC opens the 本阵 邻里 menu focused on that character")

	# 3. Clicking 邻里图鉴 -> jumps straight into Codex 邻里卷 detail drawer with return button
	game.pages.camp.neighbors_panel.codex_link_btn.pressed.emit()
	await tree.process_frame
	var cpage = game.codex_page
	check.call(game.active_page == "codex" and cpage.active_volume == "neighbors"
		and cpage.active_detail_id == "pet_mikan" and cpage.is_detail_open()
		and cpage.origin_back_btn.visible and cpage.origin_back_btn.text == "返回邻里",
		"npc ui: jumping from 邻里茶话 opens Codex 邻里卷 drawer with return-to-neighbors shortcut")

	# 4. Codex 邻里卷 displays all 10 cards, silhouette for unmet & color portrait for met, and Visit button
	cpage.close_detail(true)
	await tree.process_frame
	check.call(cpage.cards.size() == 10 and cpage.tally_label.text == "已录 2 / 10"
		and cpage.cards["pet_mikan"].caption.text == "蜜柑"
		and cpage.cards["blacksmith_genzo"].caption.text == "未识"
		and cpage.cards["blacksmith_genzo"].npc_portrait.masked,
		"npc ui: Codex 邻里卷 renders met NPCs in color and unmet NPCs as silhouettes without leaking names")

	cpage.open_entry("neighbors", "blacksmith_genzo")
	await tree.process_frame
	check.call(cpage.detail_visit_btn.visible, "npc ui: Codex 邻里卷 detail drawer exposes Visit button")
	cpage.detail_visit_btn.pressed.emit()
	await tree.process_frame
	check.call(game.active_page == "camp" and game.pages.camp.active_drawer == "neighbors"
		and game.pages.camp.neighbors_panel.selected_npc_id == "blacksmith_genzo",
		"npc ui: clicking 去拜访 in Codex jumps straight to that NPC in 邻里茶话")

	game.queue_free()
	await tree.process_frame
