extends RefCounted
## 锻造坊界面回归测试：CampDock 入口解封、快捷键 9、四工位切换、Esc 收回、居所/远征联动与减动效。

const GameScene = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Controller = preload("res://scripts/controllers/game_controller.gd")
const ForgeContract = preload("res://scripts/contracts/forge_contract.gd")
const UiAudio = preload("res://scripts/views/shared/ui_audio.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")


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
		check.call(_count_option_buttons(ui.pages.forge) == 0,
			"forge ui: zero office-style OptionButton controls in " + station)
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
	check.call(forge.salvage_btn.get_theme_stylebox("normal").kind == forge.primary_seal_btn.get_theme_stylebox("normal").kind
		and forge.salvage_btn.get_theme_font_size("font_size") == forge.primary_seal_btn.get_theme_font_size("font_size")
		and forge.salvage_btn.size.y == forge.primary_seal_btn.size.y,
		"forge ui: salvage confirmation matches the refine seal")

	forge._selected_recipe_id = "farshot"
	var rack_grid: GridContainer = forge.body_host.get_child(0).get_child(0).get_child(0)
	rack_grid.get_child(-1).pressed.emit()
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
	var close_button := forge.drawer_box.find_child("CloseDrawer", true, false) as Button
	check.call(close_button.get_parent() == forge.drawer_gold_lbl.get_parent().get_parent()
		and close_button.get_index() == 1 and close_button.get_parent().get_child_count() == 2
		and forge.body_host.get_child(0) is PanelContainer,
		"forge ui: recipe tray follows the header and the balance sits next to close")
	model.state.materials.dust = dust_needed
	model.changed.emit()
	await tree.process_frame
	dust_price = forge.inscription_costs.get_child(2)
	check.call(not forge.primary_seal_btn.disabled and not dust_price.text.contains("[color=")
		and dust_price.tooltip_text.is_empty(), "forge ui: sufficient materials clear the shortage state")
	check.call(forge.handle_escape() and forge._ins_tab == 0 and forge.is_drawer_open(),
		"forge ui: Escape opens the existing rack")

	ui.pages.forge.forge_action_requested.emit("forge_equip_inscription", "%d@knight" % uid)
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

	# 6. 远征页药油胶囊随涂抹状态同步更新
	ui.pages.forge.forge_action_requested.emit("forge_brew_oil", "whetstone")
	ui.pages.forge.forge_action_requested.emit("forge_apply_oil", "whetstone@0")
	await tree.process_frame
	ui._navigate("expedition")
	check.call(ui.expedition.oil_button != null and ui.expedition._oil_pill_label.text == "余3场",
		"forge ui: expedition bar shows active team oil and remaining charges")

	ui._navigate("forge")
	# 7. 减动效模式同步到锻造坊舞台并立即收束活动补间
	ui.pages.forge.open_station("smelt")
	ui.pages.forge.set_motion_enabled(false)
	check.call(not ui.pages.forge.stage.motion_enabled and ui.pages.forge._drawer_tween == null and ui.pages.forge._folio_tween == null,
		"forge ui: reduced motion disables forge stage animations and settles all active tweens")

	await _check_folio_height(tree, forge, check)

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
	ui.pages.forge.sound_requested.emit("furnace_bellows")
	ui.pages.forge.sound_requested.emit("oil_brew")
	ui.pages.forge.sound_requested.emit("anvil_tink")
	check.call(
		"hall_hover" in ui.ui_audio.recent_requested_kinds
		and "furnace_bellows" in ui.ui_audio.recent_requested_kinds
		and "oil_brew" in ui.ui_audio.recent_requested_kinds
		and "anvil_tink" in ui.ui_audio.recent_requested_kinds,
		"forge audio: bespoke smithy Foley routes cleanly through UiAudio.play_forge")

	ctrl.dispose()
	ui.queue_free()
	await tree.process_frame

func _check_folio_height(tree: SceneTree, forge: Control, check: Callable) -> void:
	forge.open_station("smelt")
	for frame in 5:
		await tree.process_frame
	var quote: String = forge.ledge_cost.source_text
	var compact_height: float = forge.drawer_box.size.y
	forge.ledge_cost.set_description((quote + "\n").repeat(4) + quote)
	for frame in 5:
		await tree.process_frame
	check.call(forge.drawer_box.size.y > compact_height,
		"forge ui: the folio grows when the price text occupies more lines")
	forge.ledge_cost.set_description(quote)
	for frame in 5:
		await tree.process_frame
	check.call(is_equal_approx(forge.drawer_box.size.y, compact_height),
		"forge ui: the folio shrinks again after the price text changes")
	forge.open_station("doctrines")
	for frame in 5:
		await tree.process_frame
	forge.close_drawer()
	forge.open_station("smelt")
	for frame in 5:
		await tree.process_frame
	check.call(is_equal_approx(forge.drawer_box.size.y, compact_height),
		"forge ui: reopening the smelter does not keep the previous station height")
