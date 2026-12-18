extends RefCounted
## 锻造坊界面回归测试：CampDock 入口解封、快捷键 9、四工位切换、Esc 收回、居所/远征联动与减动效。

const GameScene = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Controller = preload("res://scripts/controllers/game_controller.gd")
const ForgeContract = preload("res://scripts/contracts/forge_contract.gd")
const UiAudio = preload("res://scripts/views/shared/audio/ui_audio.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const ForgeRosterWall = preload("res://scripts/views/forge/forge_roster_wall.gd")


class MemorySaves extends RefCounted:
	var warning := ""
	var writable := true
	var data := {}
	func read() -> Dictionary: return {}
	func write(state: Dictionary) -> Error:
		data = state.duplicate(true)
		return OK
	func latest_reset_backup() -> String: return ""


class MemoryPrefs extends RefCounted:
	func read() -> Dictionary: return {}
	func write(_v: Dictionary) -> Error: return OK


func _count_option_buttons(node: Node) -> int:
	var n: int = 1 if node is OptionButton else 0
	for child in node.get_children():
		n += _count_option_buttons(child)
	return n


func run(tree: SceneTree, check: Callable) -> void:
	var model := Model.new()
	model.state.camp = 6
	model.state.gold = 8000
	model.state.wood = 400
	for mk in ["iron", "hide", "dust", "ash", "amber"]:
		model.state.materials[mk] = 200
	var ctrl := Controller.new(model, MemorySaves.new(), MemoryPrefs.new())
	var ui: Control = GameScene.instantiate()
	tree.root.add_child(ui)
	ctrl.attach_view(ui, false)
	await tree.process_frame

	# 1. CampDock 锻造坊入口已解封且牌匾可见
	check.call(not ui.nav.forge.disabled, "forge ui: CampDock forge building is enabled")
	check.call(ui.camp_dock.has_node("Forge/Plaque") and ui.camp_dock.get_node("Forge/Plaque").visible,
		"forge ui: CampDock forge plaque is visible")
	check.call(ui.pages.has("forge") and ui.PAGE_NAMES.has("forge"), "forge ui: ForgePage is mounted and registered")

	# 2. 点击入口导航至锻造坊，初始全景无抽屉、底栏可见、顶沿工位吊签隐藏
	ui._navigate("forge")
	await tree.process_frame
	check.call(ui.active_page == "forge" and ui.pages.forge.visible, "forge ui: navigating opens ForgePage")
	check.call(not ui.pages.forge.is_drawer_open(), "forge ui: enters panoramic workshop overview by default")
	check.call(ui.pages.forge.veranda_bar.visible and not ui.pages.forge.eave_bar.visible,
		"forge ui: panoramic view shows veranda trough and hides top eave rail")

	# Hidden pages catch up on navigation, including the shop embedded in camp.
	var bag_gold := int(ui.pages.bag._snapshot.get("gold", -1))
	model.state.gold += 1
	model.changed.emit()
	check.call(int(ui.pages.forge._snapshot.gold) == int(model.state.gold)
		and int(ui.pages.bag._snapshot.get("gold", -1)) == bag_gold,
		"page refresh: a new snapshot updates the visible forge and skips the hidden bag")
	ui._navigate("bag")
	check.call(int(ui.pages.bag._snapshot.gold) == int(model.state.gold),
		"page refresh: opening bag presents the latest snapshot immediately")
	ui._return_to_camp()
	var forge_gold := int(ui.pages.forge._snapshot.gold)
	model.state.gold += 1
	model.changed.emit()
	check.call(int(ui.presentation.gold) == int(model.state.gold)
		and int(ui.pages.forge._snapshot.gold) == forge_gold,
		"page refresh: closed management keeps the latest snapshot without updating forge")
	ui._navigate("shop")
	check.call(int(ui.pages.shop._snapshot.gold) == int(model.state.gold),
		"page refresh: opening embedded shop presents the latest snapshot immediately")
	ui._navigate("forge")

	# 3. 打开四大工位折帖：无 OptionButton、顶沿吊签显现并让位底栏、单朱印主钮可见
	for station in ["smelt", "inscriptions", "doctrines", "oils"]:
		ui.pages.forge.open_station(station)
		await tree.process_frame
		check.call(ui.pages.forge.active_station == station and ui.pages.forge.drawer.visible,
			"forge ui: opens workshop drawer for " + station)
		check.call(ui.pages.forge.eave_bar.visible and not ui.pages.forge.veranda_bar.visible,
			"forge ui: active station toggles top eave rail and hides veranda for " + station)
		check.call(_count_option_buttons(ui.pages.forge) == 1,
			"forge ui: only the shared unit selector is an OptionButton in " + station)
		check.call(ui.pages.forge.primary_seal_btn.visible,
			"forge ui: single primary hanko seal visible in " + station)

	# Batch selection, preview and resource changes share one action contract.
	var forge = ui.pages.forge
	forge.open_station("smelt")
	var batch_names := ["SmeltBatch1", "SmeltBatch10", "SmeltBatch100", "SmeltBatch1000", "SmeltBatch1000000", "SmeltBatchMax"]
	var batch_texts := ["1", "10", "100", "1k", "1m", "max"]
	for i in batch_names.size():
		var batch_button := forge.body_host.find_child(batch_names[i], true, false) as Button
		check.call(batch_button != null and batch_button.text == batch_texts[i], "forge batches: selector displays " + batch_texts[i])
	var max_button := forge.body_host.find_child("SmeltBatchMax", true, false) as Button
	max_button.pressed.emit()
	check.call(forge.body_host.get_child(0).to_amt == 100 and not forge.primary_seal_btn.disabled,
		"forge batches: max previews the full affordable amount beyond the old cap")
	model.state.wood = 12
	model.notify_changed()
	check.call(forge.body_host.get_child(0).to_amt == 3, "forge batches: max follows live stock")
	var million_button := forge.body_host.find_child("SmeltBatch1000000", true, false) as Button
	million_button.pressed.emit()
	check.call(forge.body_host.get_child(0).to_amt == 1_000_000 and forge.primary_seal_btn.disabled,
		"forge batches: an unaffordable fixed option retains its full quote")
	var fees: Array[Node] = forge.inscription_costs.get_children()
	check.call(not fees.is_empty() and not fees[0].tooltip_text.is_empty() and not forge.ledge_cost.source_text.contains("缺"),
		"forge batches: insufficient material shows the deficit on the fee only")
	check.call(forge._cycle_station_selection(-1), "forge batches: scrolling advances from 1m to max")
	forge._rebuild_folio()
	check.call(forge.body_host.get_child(0).to_amt == 3, "forge batches: the scroll selects the next tier")
	model.state.wood = 400
	model.notify_changed()

	# 熔炉右侧红管：转料进度与剩余份数、终止铁牌
	check.call(model.execute("forge_smelt", "wood@iron@3").ok, "forge smelt pipe: arms a 3-batch smelt job for the pipe check")
	model.notify_changed()
	await tree.process_frame
	forge.open_station("smelt")
	await tree.process_frame
	var cancel_plate := forge.smelt_table.find_child("SmeltCancelButton", true, false) as Button
	check.call(forge.smelt_table.has_smelt_job() and forge.smelt_table._job_left == 3
		and forge.smelt_table._job_target == "iron" and cancel_plate != null and cancel_plate.visible,
		"forge smelt pipe: running job shows furnace pipe progress, remaining batches and cancel plate")
	ctrl.tick(0.25)
	check.call(is_equal_approx(forge.smelt_table._job_progress, 0.25 / 12.0), "smelt pipe follows fractional ticks without waiting for a snapshot")
	forge.smelt_table.batch_selected.emit(0)
	forge.smelt_table.pair_selected.emit("wood", "hide")
	check.call(forge.smelt_table.get_primary_control().disabled, "append UI: target mismatch blocked")
	forge.smelt_table.pair_selected.emit("hide", "iron")
	check.call(forge.smelt_table.get_primary_control().disabled, "append UI: source mismatch blocked")
	forge.smelt_table.pair_selected.emit("wood", "iron")
	check.call(not forge.smelt_table.get_primary_control().disabled, "append UI: same pair unlocked")
	forge.smelt_table.smelt_triggered.emit()
	await tree.process_frame
	await tree.process_frame
	check.call(model.snapshot().forge.smelt_job.left == 4 and forge.smelt_table._job_left == 4, "append UI: remaining count refreshed")
	cancel_plate.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	check.call(model.snapshot().forge.smelt_job.is_empty() and not forge.smelt_table.has_smelt_job() and not cancel_plate.visible,
		"forge smelt pipe: pressing the cancel plate terminates the unfinished smelt job")

	# Q/E 步进切工位与 Esc 收回折帖
	var before_station: String = ui.pages.forge.active_station
	ui.pages.forge.step_station(1)
	await tree.process_frame
	check.call(ui.pages.forge.active_station != before_station, "forge ui: Q/E station stepping switches folio")
	check.call(ui.pages.forge.handle_escape(), "forge ui: Escape closes active drawer first")
	check.call(not ui.pages.forge.is_drawer_open(), "forge ui: drawer closes cleanly to panoramic view")
	check.call(ui.pages.forge.veranda_bar.visible and not ui.pages.forge.eave_bar.visible,
		"forge ui: closing drawer restores panoramic veranda and hides eave rail")

	# 4. 居所装备页展示刀铭条，并可跳转锻造坊刀铭与熔炉；未装配刀铭支持二段熔毁确认
	ui.pages.forge.forge_action_requested.emit("forge_craft_inscription", "ironwall")
	await tree.process_frame
	var uid := int(model.snapshot().forge.rack[0].uid)
	ui.pages.forge.open_station("inscriptions")
	await tree.process_frame
	check.call(ui.pages.forge.salvage_btn.visible and ui.pages.forge.salvage_btn.text == "熔毁",
		"forge ui: unequipped inscription offers quiet salvage button")
	ui.pages.forge.salvage_btn.pressed.emit()
	await tree.process_frame
	check.call(ui.pages.forge.salvage_btn.text == "确认熔毁？",
		"forge ui: salvage button arms 2-step confirmation before destroying inscription")
	check.call(ui.pages.forge.anvil_table.visible and ui.pages.forge.anvil_table.is_salvage_armed(),
		"forge ui: anvil close-up hearth enters armed crimson salvage state")

	forge._selected_recipe_id = "farshot"
	var add_peg := forge.anvil_table.find_child("ForgeNewStampPeg", true, false) as Button
	check.call(add_peg != null, "forge ui: anvil rack exposes trailing + forging stamp peg")
	add_peg.pressed.emit()
	var dust_needed := int(model.snapshot().forge.recipes.filter(func(recipe): return recipe.id == "farshot")[0].cost.mats.dust)
	model.state.materials.dust = dust_needed - 1
	model.changed.emit()
	await tree.process_frame
	var dust_price: RichTextLabel = forge.inscription_costs.get_child(2)
	check.call(forge.primary_seal_btn.disabled and not forge.ledge_cost.visible
		and dust_price.get_parsed_text().replace(Typography.KEEP_TOGETHER, "").strip_edges() == str(dust_needed)
		and dust_price._parts.has([str(dust_needed), Color("ff8a77")]) and dust_price.tooltip_text == "还差 1 星尘"
		and forge.inscription_costs.get_child(0).tooltip_text.is_empty()
		and forge.inscription_costs.get_child(1).tooltip_text.is_empty(),
		"forge ui: only the deficient inscription material shows a red amount and shortage tooltip")
	check.call(forge.back_to_camp_btn.text == "‹ 工坊" and forge.top_right_bar.visible and forge.eave_bar.visible,
		"forge ui: close-up mode toggles top-left return pass, receding eave plaques and quiet purse")
	model.state.materials.dust = dust_needed
	model.changed.emit()
	await tree.process_frame
	dust_price = forge.inscription_costs.get_child(2)
	check.call(not forge.primary_seal_btn.disabled and not dust_price.text.contains("[color=")
		and dust_price.tooltip_text.is_empty(), "forge ui: sufficient materials clear the shortage state")
	check.call(forge.handle_escape() and forge._ins_tab == 0 and forge.is_drawer_open(),
		"forge ui: Escape returns from craft patterns to the existing rack")

	ui.pages.forge.forge_action_requested.emit("forge_equip_inscription", "%d@knight" % uid)
	await tree.process_frame

	# #92: 刀铭铁砧底部点将槽点击已装配角色应成功卸下刀铭
	forge.open_station("inscriptions")
	await tree.process_frame
	var owner_crest := forge.anvil_table.find_child("Crest_knight", true, false) as Button
	check.call(owner_crest != null, "forge #92: anvil crest rail shows equipped owner plaque")
	if owner_crest != null:
		owner_crest.pressed.emit()
		await tree.process_frame
	check.call(String(model.snapshot().forge.rack[0].owner) == "",
		"forge #92: clicking equipped owner crest on anvil unequips inscription cleanly")
	ui.pages.forge.forge_action_requested.emit("forge_equip_inscription", "%d@knight" % uid)
	await tree.process_frame

	# #43: 延迟挂载的锻造坊必须正确连接 station_changed 与 npc_veranda_requested
	check.call(ui.pages.forge.station_changed.get_connections().size() >= 1
		and ui.pages.forge.npc_veranda_requested.get_connections().size() >= 1,
		"forge #43: lazy-mounted ForgePage connects station_changed and npc_veranda_requested")
	ui.pages.forge.open_station("oils")
	await tree.process_frame
	check.call(String(ui.camp_dock.ambient_audio._forge_station) == "oils",
		"forge #43: station_changed refreshes ambient audio forge station context")
	ui.pages.forge.npc_veranda_requested.emit("blacksmith_genzo")
	await tree.process_frame
	check.call(ui.active_page == "camp" and String(ui.pages.camp.active_drawer) == "neighbors",
		"forge #43: Genzo veranda jump routes to camp veranda cleanly")
	ui._navigate("forge")
	await tree.process_frame

	ui._navigate("roster")
	ui._select_hero("knight")
	await tree.process_frame
	check.call(ui.refs.roster_browser.inscription_label.text.contains("铁壁铭"),
		"forge ui: residence equipment tab displays equipped inscription")
	ui.pages.camp.forge_smelt_requested.emit("iron")
	await tree.process_frame
	check.call(ui.active_page == "forge" and ui.pages.forge.active_station == "smelt",
		"forge ui: camp smelt shortcut opens forge smelter drawer")

	# 5. 源藏漆木小茶托（CampNpcQuickMenu）响应交互并支持 Esc 关闭
	ui.pages.forge.close_drawer()
	ui.pages.forge._open_genzo_card()
	await tree.process_frame
	check.call(ui.pages.forge.quick_menu.is_open and ui.pages.forge.quick_menu.current_npc_id == "blacksmith_genzo" and ui.pages.forge.quick_menu.current_venue_id == "forge",
		"forge ui: Genzo opens unified CampNpcQuickMenu for forge venue")
	check.call(ui.pages.forge.handle_escape() and not ui.pages.forge.quick_menu.is_open,
		"forge ui: Escape closes Genzo quick menu cleanly")

	# 6. 远征页药油胶囊随涂抹状态同步更新；#91 铜釜战旗拦截满场同油直熬抹旗
	ui.pages.forge.forge_action_requested.emit("forge_brew_oil", "whetstone")
	ui.pages.forge.forge_action_requested.emit("forge_apply_oil", "whetstone@0")
	await tree.process_frame
	ui.pages.forge.open_station("oils")
	ui.pages.forge._selected_oil_id = "whetstone"
	ui.pages.forge._rebuild_folio()
	await tree.process_frame
	var gold_before_banner := int(model.state.gold)
	var banner0 := ui.pages.forge.cauldron_table.find_child("WarBanner_0", true, false) as Button
	if banner0 != null:
		banner0.pressed.emit()
		await tree.process_frame
	check.call(int(model.state.gold) == gold_before_banner and int(model.snapshot().forge.team_oils[0].charges) == 3,
		"forge #91: CauldronTable war banner blocks redundant brew-and-apply on full-charge same oil")
	ui._navigate("expedition")
	check.call(ui.expedition.oil_button != null and ui.expedition._oil_pill_label.text == "余3场",
		"forge ui: expedition bar shows active team oil and remaining charges")

	ui._navigate("forge")
	# 7. 减动效模式同步到锻造坊舞台并立即收束活动补间
	ui.pages.forge.open_station("smelt")
	ui.pages.forge.set_motion_enabled(false)
	check.call(not ui.pages.forge.stage.motion_enabled and ui.pages.forge._drawer_tween == null and ui.pages.forge._folio_tween == null,
		"forge ui: reduced motion disables forge stage animations and settles all active tweens")

	await _check_closeup_tables(tree, forge, check)

	# 8. 契约、音效路由与防双响回归验证
	var snap_errors := ForgeContract.validate_snapshot(model.snapshot().forge)
	check.call(snap_errors.is_empty(), "forge contract: snapshot passes canonical schema validator")
	var all_sounds_valid := true
	for snd: String in ForgeContract.VALID_SOUNDS:
		if not (snd in UiAudio.KNOWN_KINDS) or not UiAudio.FORGE_VOLUME_DB.has(snd):
			all_sounds_valid = false
			break
	check.call(all_sounds_valid, "forge contract: all ForgeContract sounds are registered in UiAudio.FORGE_VOLUME_DB")
	var all_custom_audio := true
	for btn_node in ui.pages.forge.find_children("*", "Button", true, false):
		var b := btn_node as Button
		if b != null and not bool(b.get_meta("ui_custom_audio", false)):
			all_custom_audio = false
			break
	check.call(all_custom_audio, "forge audio: all forge buttons declare ui_custom_audio to prevent double-firing")
	ui.ui_audio.clear_requested_log()
	ui.pages.forge.stage.feedback_audio_requested.emit("hall_hover")
	ui.pages.forge.sound_requested.emit("bellows_draw")
	ui.pages.forge.sound_requested.emit("molten_pour")
	ui.pages.forge.sound_requested.emit("quench_hiss")
	ui.pages.forge.sound_requested.emit("cork_pop")
	ui.pages.forge.sound_requested.emit("oil_pour")
	check.call(
		"hall_hover" in ui.ui_audio.recent_requested_kinds
		and "bellows_draw" in ui.ui_audio.recent_requested_kinds
		and "molten_pour" in ui.ui_audio.recent_requested_kinds
		and "quench_hiss" in ui.ui_audio.recent_requested_kinds
		and "cork_pop" in ui.ui_audio.recent_requested_kinds
		and "oil_pour" in ui.ui_audio.recent_requested_kinds,
		"forge audio: bespoke smithy & tabletop Foley routes cleanly through UiAudio.play_forge")

	ctrl.dispose()
	ui.queue_free()
	await tree.process_frame

func _check_closeup_tables(tree: SceneTree, forge: Control, check: Callable) -> void:
	# Verify all 4 dedicated physical craft tabletops switch cleanly, stay mutually exclusive, and sync ambient station.
	var pairs := [
		["smelt", forge.smelt_table],
		["inscriptions", forge.anvil_table],
		["doctrines", forge.scroll_table],
		["oils", forge.cauldron_table],
	]
	for p in pairs:
		var st_key: String = p[0]
		var tbl: Control = p[1]
		var methods_ok := true
		for mname: String in ForgeContract.TABLE_INTERFACE_METHODS:
			if not tbl.has_method(mname):
				methods_ok = false
				break
		check.call(methods_ok, "forge contract: tabletop %s implements unified ForgeCloseupBase interface" % st_key)
		forge.open_station(st_key)
		await tree.process_frame
		check.call(tbl.visible and forge.closeup_host.visible, "forge close-up: activates dedicated tabletop for " + st_key)
		for other in pairs:
			if other[0] != st_key:
				check.call(not (other[1] as Control).visible, "forge close-up: hides inactive tabletop %s while on %s" % [other[0], st_key])
	forge.close_drawer()
	await tree.process_frame
	check.call(not forge.closeup_host.visible and forge.back_to_camp_btn.text == "‹ 庭院",
		"forge close-up: closing zooms back to panoramic workshop and restores courtyard return pass")

	# Verify 50-hero late-game crest rail paging + expandable Washi Roster Book filtering & Esc dismissal.
	forge.open_station("inscriptions")
	await tree.process_frame
	var fake_targets: Array = []
	var jobs := ["warden", "spear", "blade", "ranger", "shadow", "mystic"]
	for i in range(50):
		fake_targets.append({
			"id": "hero_%02d" % i,
			"name": "武士%02d" % (i + 1),
			"job": jobs[i % jobs.size()],
			"level": 10 + (i % 40),
			"gear": 5,
			"team": 0 if i < 5 else (1 if i < 10 else -1),
			"locked": false,
			"inscription_uid": 0,
			"inscription_label": "",
		})
	var anvil: ForgeAnvilTable = forge.anvil_table
	anvil.set_equip_targets_preview(fake_targets)
	await tree.process_frame
	var st0 := anvil.get_crest_rail_state()
	check.call(int(st0.visible_count) == anvil.RAIL_PAGE_SIZE and String(st0.page_text) == "1 / 9",
		"forge 50-hero: crest rail pages cleanly at 6 plaques/page across 50 heroes")
	check.call(bool(st0.roster_book_visible),
		"forge 50-hero: exposes Roster Book clasp when roster exceeds 6 heroes")
	anvil.open_roster_book()
	await tree.process_frame
	check.call(anvil.is_roster_book_open() and anvil.has_blocking_overlay() and int(anvil.get_crest_rail_state().book_grid_count) == 50,
		"forge 50-hero: Armory Nameplate Wall renders all 50 heroes in 4-column hanging plaque wall and reports blocking overlay")
	check.call(not forge.step_station(1),
		"forge 50-hero: step_station yields while Armory Nameplate Wall blocking overlay is open")
	check.call(anvil.find_child("RosterWallSignboard", true, false) != null
		and not ForgeRosterWall.hero_portrait("", "knight").is_empty(),
		"forge 50-hero: Armory Nameplate Wall displays inscription signboard and resolves 16-bit hero sprite portraits")
	anvil.set_roster_book_filter("team0")
	check.call(int(anvil.get_crest_rail_state().book_grid_count) == 5,
		"forge 50-hero: squad filter narrows Roster Book to Team 1 (5 heroes)")
	anvil.set_roster_book_filter("all", "", "武士48")
	check.call(int(anvil.get_crest_rail_state().book_grid_count) == 1,
		"forge 50-hero: live search pinpoints a single hero out of 50")
	var search_input := anvil.find_child("RosterBookSearch", true, false) as LineEdit
	if search_input != null:
		search_input.grab_focus()
		var q_ev := InputEventKey.new()
		q_ev.keycode = KEY_Q
		q_ev.pressed = true
		check.call(not forge.handle_shortcut(q_ev, search_input.get_viewport()),
			"forge 50-hero: typing Q/E inside Roster Book search never hijacks station switching")
	check.call(forge.handle_escape() and not anvil.is_roster_book_open() and forge.is_drawer_open(),
		"forge 50-hero: Escape closes Roster Book first while staying on Anvil close-up")
	anvil.set_roster_book_filter("all")

	# Verify craft-mode 3-stage progression cards, quench_weather indicator, single-fire craft audio,
	# newest-crafted auto-selection, and veranda_jump signal parity.
	forge._ins_tab = 1
	forge._rebuild_folio()
	await tree.process_frame
	check.call(anvil.find_child("CraftTierCard_1", true, false) != null
		and anvil.find_child("CraftTierCard_2", true, false) != null
		and anvil.find_child("CraftTierCard_3", true, false) != null,
		"forge craft preview: displays 3-stage Tier I/II/III growth cards inside bottom walnut rail")

	var before_rack_n: int = (forge._forge.get("rack", []) as Array).size()
	var fired_sounds: Array[String] = []
	var sound_cb := func(k: String): fired_sounds.append(k)
	forge.sound_requested.connect(sound_cb)
	forge.handle_confirm()
	await tree.process_frame
	forge.sound_requested.disconnect(sound_cb)
	var after_rack: Array = forge._forge.get("rack", [])
	check.call(after_rack.size() == before_rack_n + 1 and forge._selected_ins_uid == int(after_rack.back().uid),
		"forge craft ux: crafting a new inscription auto-selects the newly forged item")
	check.call(fired_sounds.count("forge_anvil") == 1,
		"forge audio: crafting fires forge_anvil exactly once (zero double emission)")

	var veranda_ids: Array[String] = []
	var veranda_cb := func(nid: String): veranda_ids.append(nid)
	forge.npc_veranda_requested.connect(veranda_cb)
	forge.quick_menu.veranda_jump_requested.emit("blacksmith_genzo")
	forge.npc_veranda_requested.disconnect(veranda_cb)
	check.call(veranda_ids == ["blacksmith_genzo"],
		"forge npc: Genzo quick menu veranda_jump_requested forwards through npc_veranda_requested")

	# Verify locked station renders full-rect click-blocking backdrop at Camp Lv 1
	var saved_camp := int(forge._forge.get("camp", 6))
	forge._forge["unlocks"]["doctrines"] = false
	forge.open_station("doctrines")
	await tree.process_frame
	check.call(forge.locked_backdrop != null and forge.locked_backdrop.visible and forge.locked_backdrop.mouse_filter == Control.MOUSE_FILTER_STOP,
		"forge locked: locked station covers dimmed tabletop with full-rect click-blocking backdrop")
	forge._forge["unlocks"]["doctrines"] = (saved_camp >= 3)

	# Verify station-signature enter sounds, backdrop anti-shake overscan, reduced-motion bellows guard,
	# temper-sand zero-qty disabled guard, and long hero name clamping.
	var enter_sounds := {}
	var es_cb := func(k: String): enter_sounds[forge.active_station] = k
	forge.sound_requested.connect(es_cb)
	for st_k: String in ["smelt", "inscriptions", "doctrines", "oils"]:
		forge.open_station(st_k)
	forge.sound_requested.disconnect(es_cb)
	check.call(
		enter_sounds.get("smelt") == "hearth_crackle"
		and enter_sounds.get("inscriptions") == "anvil_tink"
		and enter_sounds.get("doctrines") == "paper"
		and enter_sounds.get("oils") == "cork_pop",
		"forge audio: each station plays its bespoke material enter cue")

	var bd: Control = forge.smelt_table.find_child("CloseupBackdrop", true, false) as Control
	check.call(bd != null and bd.offset_left <= -4.0 and bd.offset_top <= -4.0 and bd.offset_right >= 4.0 and bd.offset_bottom >= 4.0,
		"forge motion: closeup backdrop overscans >= 4px to prevent black edges during impact shake")

	forge.set_motion_enabled(false)
	forge.open_station("smelt")
	await tree.process_frame
	forge.smelt_table.get_primary_control().button_down.emit()
	check.call(not forge.smelt_table.is_processing(),
		"forge motion: pressing bellows in reduced-motion mode never restarts _process loop")

	forge.open_station("inscriptions")
	forge._ins_tab = 1
	var snap_sand: Dictionary = forge._snapshot.duplicate(true)
	if not snap_sand.has("bag"):
		snap_sand["bag"] = {}
	snap_sand["bag"]["charms"] = {"temper_ready": 1}
	snap_sand["bag"]["slots"] = []
	forge.present(snap_sand)
	await tree.process_frame
	var sand_btn := anvil.find_child("SprinkleTemperSandButton", true, false) as Button
	var sand_emits := 0
	var sand_cb := func(_id: String): sand_emits += 1
	forge.bag_item_use_requested.connect(sand_cb)
	if sand_btn != null:
		sand_btn.pressed.emit()
	forge.bag_item_use_requested.disconnect(sand_cb)
	check.call(sand_btn != null and sand_btn.visible and sand_btn.disabled and sand_emits == 0,
		"forge ui: active temper_ready with 0 sand pouches shows disabled status without firing item use")

	var clamped := ForgeCloseupBase.clamp_text_width(Typography.HEADING, "极长武士测试名称超出牌宽展示", 14, 96.0)
	check.call(clamped.ends_with("…") and Typography.text_size(Typography.HEADING, clamped, 14).x <= 96.5,
		"forge ui: clamp_text_width safely ellipsizes long hero names within crest plaque bounds")

	var rack_scroll_left := anvil.find_child("RackScrollLeftButton", true, false) as Button
	var rack_scroll_right := anvil.find_child("RackScrollRightButton", true, false) as Button
	check.call(rack_scroll_left != null and rack_scroll_right != null,
		"forge 50-inscription: rack exposes left/right brass scroll buttons for large collections")

	# #58: 焦点条穿透铁砧、8枚刀铭显示翻页箭头、挂牌与名牌转发鼠标滚轮
	var focus_slip := anvil.find_child("AnvilFocusSlip", true, false) as Control
	check.call(focus_slip != null and focus_slip.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"forge #58: AnvilFocusSlip ignores mouse so lower half of ForgeAnvilHit stays interactive")
	var snap8: Dictionary = forge._snapshot.duplicate(true)
	var fake_rack: Array = []
	for idx8 in range(8):
		fake_rack.append({
			"uid": 100 + idx8, "kind": "ironwall", "name": "铁壁铭", "label": "铁壁铭 I",
			"subtitle": "", "accent": "a87c4f", "tier": 1, "max_tier": 3,
			"owner": "", "owner_name": "", "owner_locked": false,
			"effect_text": "", "next_effect_text": "", "next_cost": {},
			"upgrade_action": {"ok": false, "reason": ""},
			"salvage_yield": {}, "salvage_action": {"ok": true, "reason": ""},
		})
	var fake_targets8: Array = []
	for ti in range(8):
		fake_targets8.append({
			"id": "h%d" % ti, "name": "武士%d" % ti, "job": "knight", "archetype": "knight",
			"visual_id": "", "level": 1, "gear": 0, "team": -1, "locked": false,
			"inscription_uid": 0, "inscription_kind": "", "inscription_label": "",
		})
	snap8["forge"]["rack"] = fake_rack
	snap8["forge"]["equip_targets"] = fake_targets8
	forge._ins_tab = 0
	forge._selected_ins_uid = 100
	forge.present(snap8)
	forge.open_station("inscriptions")
	await tree.process_frame
	await tree.process_frame
	var rack_scroll := anvil.find_child("AnvilRackScroll", true, false) as ScrollContainer
	var rack_row := anvil.find_child("AnvilRackRow", true, false) as HBoxContainer
	var crest_row := anvil.find_child("SamuraiCrestRail", true, false) as HBoxContainer
	check.call(rack_scroll_right.visible,
		"forge #58: 8 inscriptions + add peg overflows 964px and reveals right scroll arrow")
	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	if rack_row != null and rack_row.get_child_count() > 0:
		(rack_row.get_child(0) as Control).gui_input.emit(wheel_down)
	check.call(rack_scroll != null and rack_scroll.scroll_horizontal > 0,
		"forge #58: mouse wheel over inscription peg scrolls AnvilRackScroll")
	if crest_row != null and crest_row.get_child_count() > 0:
		(crest_row.get_child(0) as Control).gui_input.emit(wheel_down)
	check.call(anvil._rail_page == 1,
		"forge #58: mouse wheel over hero crest plaque pages SamuraiCrestRail")

	check.call(forge.scroll_table.find_child("ScrollBlueprintFold", true, false) != null,
		"forge doctrines: ScrollTable renders right-hand illustrated blueprint fold & 5-stage hanko track")
	forge.open_station("doctrines")
	for did: String in ["tempering", "smelting", "engraving", "provisions"]:
		forge._selected_doctrine_id = did
		forge._rebuild_folio()
		await tree.process_frame
	check.call(forge.scroll_table.visible and forge._selected_doctrine_id == "provisions",
		"forge doctrines: cycling all 4 illustrated blueprints renders cleanly with registered icons")

	var audio_probe := UiAudio.new()
	var all_wavs_ok := true
	for snd_k: String in ForgeContract.VALID_SOUNDS:
		var stream: AudioStream = audio_probe._stream_for(snd_k)
		if not (stream is AudioStreamWAV) or (stream as AudioStreamWAV).data.is_empty():
			all_wavs_ok = false
			break
	audio_probe.free()
	check.call(all_wavs_ok, "forge audio: all 20 ForgeContract WAV buffers synthesize cleanly with non-empty PCM")
	forge.close_drawer()
