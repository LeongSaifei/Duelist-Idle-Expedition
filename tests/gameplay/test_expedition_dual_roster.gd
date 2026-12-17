extends SceneTree
## 回归测试：远征页极简拖拽「和纸双营点将卷」（无卡片按钮/无完成键/自动保存）、图上字下底栏与极简竖排和纸药油浮笺。
const ExpeditionPage = preload("res://scenes/ui/components/expedition_preparation.tscn")
const FloatingStatus = preload("res://scenes/ui/windows/floating_status.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Provider = preload("res://scripts/models/expedition/expedition_provider.gd")
const Controller = preload("res://scripts/controllers/expedition_controller.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const UIIcons = preload("res://scripts/views/shared/icons/ui_icons.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")

var checks := 0
var failures := 0

func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("PASS: " + msg)
	else:
		failures += 1
		push_error("FAIL: " + msg)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n := 3) -> void:
	for _i in n:
		await process_frame

var observed_maps := 0

func _on_map_observer(_texture: Texture2D, _locations: Array, _selected: String) -> void:
	observed_maps += 1

func _check_training_route(page: Control) -> void:
	var selected: String = page.map_view.selected_id
	page.training_button.pressed.emit()
	await _frames()
	var panel: Control = page.training_panel
	check(panel.route.get_script() == page.map_view.get_script() and panel.route.locations.size() == 21,
		"teaching map uses expedition landmarks and scrolling")
	check(not page.map_view.is_visible_in_tree() and panel.route.size == page.arena_host.size
		and not panel._paper.visible and not panel.board.visible, "only the full-size teaching map is active")
	var target: String = panel.route.locations.back().id
	panel.route.ensure_location_visible(target, true)
	var marker: Button = panel.route.marker_for(target)
	marker.pressed.emit()
	panel._tips.pressed.emit()
	await _frames()
	check(panel._paper.visible and panel._lesson == 20 and not panel.board.visible, "a marker selects without starting")
	page.handle_back()
	check(not panel._paper.visible and panel.route.visible, "back dismisses the optional hint first")
	marker.double_clicked.emit()
	await _frames()
	check(not panel.route.visible and panel.board.size == page.arena_host.size and panel._start.disabled
		and panel._frame.phase == "deploy", "double click opens full-size deployment without combat")
	page.handle_back()
	check(panel.route.visible and panel.route.selected_id == target, "return to the selected lesson")
	page.handle_back()
	await _frames()
	check(page.training_panel == null and page.map_view.is_visible_in_tree() and page.map_view.selected_id == selected,
		"exit restores campaign selection")

func _run() -> void:
	_check_paladin_contact()
	var model := Model.new()
	var saved := model.export_state()
	saved.party = ["knight", "ranger", "cleric"]
	saved.party_b = ["cleric"]
	model.restore_state(saved)
	check(model.party_of(0) == ["knight", "ranger"] and model.party_of(1).is_empty(),
		"restore: trimming Team A at capacity keeps its discarded member in reserve")
	saved.party = ["unknown"]
	saved.party_b = ["knight", "cleric"]
	model.restore_state(saved)
	check(model.party_of(0) == ["knight"] and model.party_of(1) == ["cleric"] and not model.has_method("begin_battle"),
		"restore: an empty Team A takes the first roster member before Team B is restored")
	model.state.camp = 12
	model.state.unlocked = 3
	model.state.gold = 99999
	for mat in ["wood", "iron", "hide", "dust", "ash", "amber"]:
		model.state.materials[mat] = 50
	for sid in ["ranger", "cleric", "mage", "rogue", "warden"]:
		model.recruit(sid)
	model.state.party = ["knight", "ranger", "cleric"]
	model.state.party_b = ["mage"]
	# 给仓库备上两瓶药油用于校验油笺浮层
	model.execute("forge_brew_oil", "whetstone")
	model.state.forge.oils["ironwax"] = 2

	# 1. 模型层原子跨营直调 / 原位互换 / 整队互换 / 约束校验
	var r1 := model.execute("party_assign", "rogue@1@-1")
	check(bool(r1.ok) and model.party_of(1) == ["mage", "rogue"], "model: assign reserve hero directly into Team B")

	var r2 := model.execute("party_assign", "cleric@1@-1")
	check(bool(r2.ok) and model.party_of(0) == ["knight", "ranger"] and model.party_of(1) == ["mage", "rogue", "cleric"], "model: atomic cross-team transfer from Team A to Team B in one step")

	var r3 := model.execute("party_assign", "knight@1@0")
	check(bool(r3.ok) and model.party_of(0) == ["mage", "ranger"] and model.party_of(1) == ["knight", "rogue", "cleric"], "model: atomic cross-team swap exchanges occupants in one step")

	var r_swap := model.execute("party_swap_teams", "")
	check(bool(r_swap.ok) and model.party_of(0) == ["knight", "rogue", "cleric"] and model.party_of(1) == ["mage", "ranger"], "model: party_swap_teams swaps Team A and Team B rosters atomically")

	model.execute("party_assign", "mage@-1@-1")
	model.execute("party_assign", "ranger@-1@-1")
	check(model.party_of(1).is_empty(), "model: Team B can be emptied back to reserve")
	var r_swap_empty := model.execute("party_swap_teams", "")
	check(not bool(r_swap_empty.ok) and String(r_swap_empty.reason).contains("暂无成员"), "model: party_swap_teams rejects when Team B is empty")

	model.execute("party_assign", "rogue@-1@-1")
	model.execute("party_assign", "cleric@-1@-1")
	var r_last := model.execute("party_assign", "knight@-1@-1")
	check(not bool(r_last.ok) and String(r_last.reason).contains("至少保留 1 名"), "model: Team A cannot remove its last remaining member")

	model.set_expedition_party_locked(0, true)
	check(not bool(model.execute("party_assign", "ranger@0@-1").ok), "model: locked Team A rejects additions")
	check(bool(model.execute("party_assign", "ranger@1@-1").ok), "model: idle Team B remains editable while Team A is locked")
	check(not bool(model.execute("party_swap_teams", "").ok), "model: party_swap_teams rejects when Team A is locked")
	model.set_expedition_party_locked(0, false)

	# 2. UI 层集成：图上字下托盘 + 零按钮拖拽双营点将卷 + 极简竖排药油浮笺
	model.state.party = ["knight", "ranger", "cleric"]
	model.state.party_b = ["mage", "rogue"]
	var page = ExpeditionPage.instantiate()
	page.theme = load("res://assets/ui/game_theme.tres")
	page.size = Vector2(1120, 700)
	root.add_child(page)
	var status = FloatingStatus.instantiate()
	root.add_child(status)
	var prov_a := Provider.new(model, 0)
	var prov_b := Provider.new(model, 1)
	var controller := Controller.new(page, status)
	controller.bind_providers([prov_a, prov_b])

	var peer_locations: Array = page.team_maps[1].locations
	prov_a.request_stage(Expedition.stage_id_at(1))
	check(is_same(page.team_maps[1].locations, peer_locations), "idle browsing keeps the peer's published route")
	var duel := Expedition.map_location(4, false)
	var monster: Dictionary = duel.enemy_entries[0]
	check(monster.boss and duel.reward.first_clear, "cached duel row keeps boss first and first-clear rewards")
	monster.name = "mutated"
	duel.reward.gold = -1
	var repeat := Expedition.map_location(4, true)
	check(repeat.enemy_entries[0].name != "mutated" and repeat.reward == Expedition.reward_for(4, false)
		and Expedition.map_location(4, false).reward == Expedition.reward_for(4, true),
		"callers cannot mutate shared monster data or either payout")

	page.party_assign_requested.connect(func(hid: String, dst_team: int, dst_slot: int):
		model.execute("party_assign", "%s@%d@%d" % [hid, dst_team, dst_slot])
		page.present_party(model.snapshot()))
	page.party_swap_teams_requested.connect(func():
		model.execute("party_swap_teams", "")
		page.present_party(model.snapshot()))
	page.forge_oil_requested.connect(func(oid: String, team_idx: int):
		model.execute("forge_apply_oil", "%s@%d" % [oid, team_idx])
		page.present_party(model.snapshot()))
	page.present_party(model.snapshot())
	await _frames(4)
	await _check_training_route(page)

	# 独立拟物案台器物校验（双队风动军旗座 · 雕刻虎符 · 釉彩陶瓷药瓶 · 木柄朱泥方印，无机械底盒与冗余文字）
	check(page.team_picker_pill.get_theme_stylebox("panel") is StyleBoxEmpty, "ui: team picker pill dismantles rectangular toolbar chrome into transparent artifact tray")
	check(page._roster_pill_icon != null and page._roster_pill_icon.texture != null and page._roster_pill_label.text == "编队", "ui: tiger tally artifact preserves roster semantic caption and icon metadata")
	check(page._oil_pill_icon != null and page._oil_pill_icon.texture != null and page._oil_pill_label.text == "药油", "ui: ceramic oil flask preserves oil semantic caption and icon metadata")
	check(is_equal_approx(page.roster_pill_button.custom_minimum_size.y, 62.0) and is_equal_approx(page.oil_button.custom_minimum_size.y, 62.0) and is_equal_approx(page.start_button.custom_minimum_size.y, 62.0), "ui: independent war-table artifacts align cleanly at 62px tabletop height")

	var pill_buttons: Array[Button] = [page.team_cards[0], page.team_cards[1], page.roster_pill_button, page.oil_button]
	for i in pill_buttons.size():
		check(is_equal_approx(pill_buttons[i].size.y, 62.0) and pill_buttons[i].get("artifact_kind") != null, "ui: map control %d renders as sculpted non-rectangular pixel artifact" % i)
	check(String(page.start_button.get("artifact_kind")) == "war_hanko_seal" and not String(page.start_button.get("seal_glyph")).is_empty(), "ui: departure action renders as carved biome-colored war hanko seal")

	# 极简拖拽点将卷校验（无完成键、卡片零按钮）
	page.roster_pill_button.pressed.emit()
	await _frames(3)
	check(page.dual_roster.visible, "ui: clicking '编队' opens drag-first dual-team scroll")
	check(page.dual_roster.find_child("DualRosterCloseButton", true, false) == null,
		"ui: header omits the close button")
	var banners: Array[Button] = page.dual_roster.camp_banners
	check(banners[0].text.is_empty() and banners[1].text.is_empty()
		and banners[0].icon != null and banners[1].icon != null,
		"ui: idle teams show flags without status text")
	var first_slot: Control = page.dual_roster.camp_slots_rows[0].get_child(0)
	page.set_battle({"stage_name": "第九关"}, 0)
	page.set_battle({"finished": true, "settlement": {"won": false}}, 1)
	check(banners[0].text == "第九关" and banners[1].text == "战败"
		and first_slot == page.dual_roster.camp_slots_rows[0].get_child(0),
		"ui: the open roster updates both status captions without rebuilding the tiles")
	page.set_battle({}, 0)
	page.set_battle({}, 1)
	check(banners[0].text.is_empty() and banners[1].text.is_empty(),
		"ui: returning to idle clears both status captions")
	var readouts: Array = page.dual_roster.camp_meta_labels[0]
	check(readouts.size() == 3 and readouts[1].position.x > readouts[0].position.x + readouts[0].size.x
		and readouts[2].position.x > readouts[1].position.x + readouts[1].size.x,
		"ui: headcount, cost and combat power have separate spacing")
	var res_tile = page.dual_roster.reserve_row.get_child(0)
	# 双击备战角色快速入当前队
	res_tile.quick_assign_active.emit("warden")
	await _frames(2)
	check(model.party_of(0).has("warden") and page.dual_roster.reserve_row.get_child_count() == 0, "ui: double-click/quick-assign moves reserve hero into active team with auto-save")
	var empty_reserve: Label = page.dual_roster.reserve_empty_label
	check(empty_reserve.visible and not page.dual_roster.reserve_scroller.visible
		and empty_reserve.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
		and empty_reserve.vertical_alignment == VERTICAL_ALIGNMENT_CENTER
		and empty_reserve.size.y >= 114.0,
		"ui: an empty reserve centers the caption within the full card area")

	# 拖拽原位互换（拖 mage 到 knight 所在槽位）
	var camp0_first = page.dual_roster.camp_slots_rows[0].get_child(0)
	camp0_first.dropped_on_tile.emit("mage", 0, 0)
	await _frames(2)
	check(model.party_of(0)[0] == "mage" and model.party_of(1).has("knight"), "ui: dropping hero onto another camp's tile swaps them atomically")

	var roster = page.dual_roster
	var card: Control = roster.camp_slots_rows[0].get_child(0)
	card._get_drag_data(card.size * 0.5)
	check(is_instance_valid(roster._drag_card) and card.modulate.a < 1.0,
		"ui: pickup shows a full card and dims its source")
	await create_timer(0.15).timeout
	check(roster._drag_card.scale.x > 1.0 and roster._drag_card.size.is_equal_approx(card.size),
		"ui: the lifted card scales up from its original dimensions")
	roster._finish_drag_card()
	await create_timer(0.24).timeout
	check(roster._drag_card == null and card.modulate.a == 1.0 and model.party_of(0)[0] == "mage",
		"ui: an unsuccessful drop lands back at its source")
	roster.set_motion_enabled(false)
	card._get_drag_data(card.size * 0.5)
	check(roster._drag_card.scale == Vector2.ONE, "ui: reduced motion keeps the follow card at its natural size")
	roster._finish_drag_card()
	check(roster._drag_card == null and card.modulate.a == 1.0, "ui: reduced motion settles the card immediately")
	roster.set_motion_enabled(true)

	# 悬停属性预览条
	page.dual_roster._on_member_hovered("mage", true)
	check(page.dual_roster.inspect_strip_label.text.contains("生命") and page.dual_roster.inspect_strip_label.text.contains("战力"), "ui: hovering hero updates live stat strip")

	# Esc 收起点将卷
	check(page.handle_back() and not page.dual_roster.visible, "ui: Esc / handle_back cleanly closes dual roster scroll")

	# 极简竖排和纸药油浮笺校验
	page.oil_button.pressed.emit()
	await _frames(3)
	check(page.oil_slip != null and page.oil_slip.visible, "ui: clicking oil button opens frameless vertical washi oil slip")
	check(page.oil_slip.rows_box.get_child_count() == 4, "ui: oil slip displays all 4 vertical oil flask rows")
	var whet_row: Button = page.oil_slip.rows_box.get_node("OilRow_whetstone")
	check(whet_row != null and not whet_row.disabled, "ui: stocked oil row is clickable")
	var stocked: Label = whet_row.find_child("OilStock", true, false)
	check(stocked.text == "持 1" and whet_row.find_child("OilStatus", true, false) == null,
		"ui: inventory is labeled when there is no active oil")
	whet_row.pressed.emit()
	await _frames(3)
	check(not page.oil_slip.visible, "ui: applying oil closes slip smoothly")
	check(page._oil_pill_label.text.contains("余") and page._oil_pill_icon.texture == UIIcons.item_at("oil_whetstone", 24) and page._oil_active_dot.visible, "ui: active oil swaps top icon to colored pixel flask and shows remaining charges below")

	page._apply_region_ui_theme(2, true)
	var dark_ink: Color = page._active_ui_theme().ink
	check(page._active_ui_theme().dark and page._team_captions[0].get_theme_color("font_color") == dark_ink and page._team_captions[1].get_theme_color("font_color") == dark_ink,
		"ui: idle team captions follow the map palette even without a new battle snapshot")
	check(page._oil_pill_icon.texture == UIIcons.item_at("oil_whetstone", 24, &"dark") and page._oil_pill_icon.texture.get_meta("icon_surface", &"") == &"dark_color",
		"ui: active oil uses the shared colored dark-surface item icon")
	check(String(page.oil_button.get("artifact_variant")) == "whetstone" and int(page.oil_button.get("pip_count")) > 0 and pill_buttons.all(func(button: Button): return is_equal_approx(button.size.y, 62.0)), "ui: oil activation tints ceramic flask glaze with charge pips and preserves tabletop alignment")
	page._apply_region_ui_theme(0, true)

	# 点击地图空白折收右上素笺密函，重选地标再次展开
	page.map_view.blank_clicked.emit()
	await create_timer(0.18).timeout
	check(not page.war_letter.visible, "ui: clicking blank map space folds WarLetter away to let the scroll breathe")
	page.map_view.location_requested.emit(Expedition.stage_id_at(0))
	await _frames(2)
	check(page.war_letter.visible, "ui: selecting a landmark smoothly unfolds WarLetter again")

	# 再次打开药油浮笺后 Esc 收起
	page.oil_button.pressed.emit()
	await _frames(2)
	whet_row = page.oil_slip.rows_box.get_node("OilRow_whetstone")
	var remaining: Label = whet_row.find_child("OilStatus", true, false)
	var empty_stock: Label = whet_row.find_child("OilStock", true, false)
	var wax_row: Button = page.oil_slip.rows_box.get_node("OilRow_ironwax")
	var replace: Label = wax_row.find_child("OilStatus", true, false)
	var wax_stock: Label = wax_row.find_child("OilStock", true, false)
	var empty_row: Button = page.oil_slip.rows_box.get_node("OilRow_windbalm")
	var inactive_stock: Label = empty_row.find_child("OilStock", true, false)
	var forge_link: Button = page.oil_slip.forge_link_button
	check(remaining.text == "余 %d 场" % model.snapshot().forge.team_oils[0].charges
		and UI.copy_ink(remaining) == UI.GREEN and empty_stock.text == "持 0",
		"ui: the active row shows remaining wins in green")
	check(replace.text == "替换" and replace.get_theme_color("font_color") == UI.SEAL
		and wax_stock.text == "持 2"
		and empty_row.find_child("OilStatus", true, false) == null,
		"ui: available alternatives show the red replacement status")
	for oil_status: Label in [remaining, replace]:
		var oil_name: Label = oil_status.get_parent().get_node("OilName")
		var name_bounds := oil_name.get_global_rect()
		var status_bounds := oil_status.get_global_rect()
		check(absf(status_bounds.get_center().y - name_bounds.get_center().y) <= 1.0
			and oil_status.get_theme_font_size("font_size") == oil_name.get_theme_font_size("font_size")
			and oil_status.get_theme_font("font") != oil_name.get_theme_font("font"),
			"ui: oil status shares the name line and font size with distinct typography")
	for stock: Label in [empty_stock, wax_stock, inactive_stock]:
		var stock_bounds: Rect2 = stock.get_global_rect()
		var detail_line := stock.get_parent()
		var effect: Label = detail_line.get_node("OilEffect")
		var upper_status := detail_line.get_parent().find_child("OilStatus", true, false) as Label
		check(is_equal_approx(stock_bounds.end.x, empty_stock.get_global_rect().end.x)
			and absf(stock_bounds.get_center().y - effect.get_global_rect().get_center().y) <= 1.0
			and (upper_status == null or is_equal_approx(upper_status.get_global_rect().end.x, stock_bounds.end.x))
			and stock.get_theme_font_size("font_size") == effect.get_theme_font_size("font_size")
			and UI.copy_ink(stock) == UI.copy_ink(empty_stock),
			"ui: gray inventory aligns with effect text and shares the status right edge")
	check(forge_link.text == "锻造坊"
		and forge_link.global_position.x > page.oil_slip.title_label.global_position.x
		and forge_link.global_position.y < whet_row.global_position.y, "ui: the forge link sits in the top right")
	check(page.handle_back() and not page.oil_slip.visible, "ui: Esc cleanly dismisses oil slip")
	var forge_requests: Array[String] = []
	page.forge_workshop_requested.connect(func(station: String): forge_requests.append(station))
	page.oil_button.pressed.emit()
	forge_link.pressed.emit()
	check(forge_requests == ["oils"] and not page.oil_slip.visible, "ui: the relocated forge button still opens the oil station")

	# 选中空乙队点出征自动打开点将卷
	model.state.party_b = []
	prov_b.request_stage(Expedition.stage_id_at(0))
	page.present_party(model.snapshot())
	page._set_selected_team(1, true)
	await _frames(2)
	page.start_button.pressed.emit()
	await _frames(2)
	check(page.dual_roster.visible and page.dual_roster.feedback_label.visible, "ui: pressing start on empty Team B opens dual roster with guidance")

	# 回归校验：「第X关」战报卡连续切换多关/多章后右缘始终钉死在距右沿 18px，绝不向左漂移
	page.close_dual_roster()
	page._set_selected_team(0, true)
	model.state.unlocked = 9
	var pinned_ok := true
	for st_idx in [0, 2, 4, 12, 17, 37, 42, 49, 1]:
		prov_a.request_stage(Expedition.stage_id_at(st_idx))
		await _frames(3)
		var right_gap: float = absf((page.map_view.size.x - (page.war_letter.position.x + page.war_letter.size.x)) - 18.0)
		if right_gap > 1.5 or absf(page.war_letter.offset_right + 18.0) > 1.0:
			pinned_ok = false
	check(pinned_ok, "ui: WarLetter stage card stays pinned 18px from right edge across repeated stage switches (no leftward drift)")

	prov_b.peers = [prov_a]
	prov_a.request_stage(Expedition.stage_id_at(0))
	prov_b.request_stage(Expedition.stage_id_at(0))
	check(prov_a.team_phase() == Provider.TeamPhase.IDLE and prov_a.can_select_stage(1).ok and prov_a.can_start(0).ok and not prov_a.occupies_stage(0).ok, "idle team can browse or start without reserving a stage")
	check(not prov_a.can_select_stage(-1).ok and not prov_a.can_start(0, true).ok, "invalid stage and confirmation outside deployment are rejected")
	check(prov_b.can_deploy(0).ok and not prov_b.can_start(0).ok, "empty team can enter deployment but cannot start combat")
	prov_a.request_deploy()
	check(prov_a.team_phase() == Provider.TeamPhase.DEPLOYMENT and not prov_a.can_start(0).ok and prov_a.can_start(0, true).ok, "deployment requires formation confirmation to start combat")
	check(prov_b.can_select_stage(0).ok and prov_b.can_deploy(0).reason == prov_a.occupies_stage(0).reason and not prov_a.occupies_stage(1).ok, "peer may inspect the reserved stage and sees its deployment reason")
	prov_a.confirm_deployment()
	check(prov_a.team_phase() == Provider.TeamPhase.BATTLE and not prov_a.can_select_stage(1).ok and prov_a.occupies_stage(0).ok, "battle holds its stage and blocks stage changes")
	page._on_tab_viewed(-1)
	var browse: Dictionary = prov_a.map_presentation().locations[Expedition.stage_index(1, 1)]
	check(browse.unlocked and not browse.available, "a busy team does not relock previously unlocked destinations")
	page.map_view.locked_preview_requested.emit(browse)
	check(page.start_button.text == "回到战场" and not page.start_button.disabled and page.start_button.icon == UIIcons.team_banner(0, 22),
		"the selected team can be viewed while previewing another destination")
	page.start_button.pressed.emit()
	check(page.viewing_team == 0 and prov_a.stage_index == 0 and prov_a.run.active(), "returning never changes the running stage")
	page._on_tab_viewed(-1)
	page._set_selected_team(1, true)
	var first: Dictionary = prov_b.map_presentation().locations[0]
	page.map_view.locked_preview_requested.emit(first)
	check(page.start_button.text == "回到战场" and not page.start_button.disabled and page.start_button.icon == UIIcons.team_banner(0, 22), "occupied preview offers the fighting team's battle")
	var marker = page.map_view.marker_for(first.id)
	check(marker != null and marker.battle_team == 0 and not page.team_tabs.visible, "occupied landmark identifies Team A without a map header")
	var team_a_caption: Label = page._team_captions[0]
	var team_b_caption: Label = page._team_captions[1]
	check(team_a_caption.text == first.label and team_b_caption.text == "闲置", "each team flag shows its live stage or idle state")
	check(marker.ink_material.get_shader_parameter("outlined") == true, "occupied preview outlines the selected landmark")
	var other_marker = page.map_view.marker_for(Expedition.stage_id_at(1))
	var motion := InputEventMouseMotion.new()
	motion.position = other_marker.get_global_transform_with_canvas() * (other_marker.size * 0.5)
	page.map_view._input(motion)
	check(other_marker.ink_material.get_shader_parameter("outlined") == true, "hover outlines a second landmark")
	motion.position = Vector2(-10, -10)
	page.map_view._input(motion)
	check(other_marker.ink_material.get_shader_parameter("outlined") == false and marker.outline_selected, "hover exit restores that landmark while the preview stays outlined")
	page.team_cards[0].pressed.emit()
	check(page.viewing_team == 0, "bottom team banner opens its active battlefield")
	page._on_tab_viewed(-1)
	page._set_selected_team(1, true)
	page.map_view.locked_preview_requested.emit(first)
	for step in 12000:
		if prov_a.team_phase() != Provider.TeamPhase.BATTLE:
			break
		prov_a.tick(1.0 / 30.0)
	check(prov_a.team_phase() == Provider.TeamPhase.COUNTDOWN and prov_b.can_deploy(0).reason == prov_a.occupies_stage(0).reason, "real settlement transitions to countdown and updates the peer's reason")
	check(page.start_button.text == "查看战报" and not page.start_button.disabled and marker.battle_team == -1, "open preview offers the report and the combat flag clears")
	page.start_button.pressed.emit()
	check(page.viewing_team == 0 and prov_a.team_phase() == Provider.TeamPhase.COUNTDOWN and not prov_b.run.active(), "report action opens the occupying team without deploying the other team")
	page._on_tab_viewed(-1)
	check(team_a_caption.text == first.label, "automatic victory countdown retains the stage caption")
	var prep := prov_a.preparation()
	var location: Dictionary = prov_a.map_presentation().locations[0]
	check(not prep.valid and not location.available and prep.reason == location.reason, "countdown disables both preparation and map before any request")
	prov_a.request_stage(Expedition.stage_id_at(1))
	prov_a.request_deploy()
	prov_a.request_start()
	check(prov_a.stage_index == 0 and not prov_a._deploying and not prov_a.run.active(), "countdown rejects stage changes, deployment and start")
	check(not prov_b.preparation().valid and prov_b.occupied_by(0) == 0, "countdown reserves the stage against the other team")
	prov_a.return_to_map()
	check(prov_a.preparation().valid and prov_b.preparation().valid and prov_b.occupied_by(0) < 0, "returning to the map releases both teams")
	var gold_before_controls := int(model.state.gold)
	prov_a.request_start()
	page.focus_team(0)
	prov_a.set_paused(true)
	page.battle_layer.pause_redeploy_button.pressed.emit()
	check(prov_a.team_phase() == Provider.TeamPhase.DEPLOYMENT and page.viewing_team == 0,
		"paused redeployment returns to the current team's deployment")
	prov_a.confirm_deployment()
	prov_a.set_paused(true)
	page.battle_layer.abort_button.pressed.emit()
	check(prov_a.run.active() and prov_a.paused, "a single retreat press preserves the paused battle")
	page.battle_layer.abort_button.pressed.emit()
	check(prov_a.team_phase() == Provider.TeamPhase.IDLE and page.viewing_team == -1
		and not model.expedition_party_locked(0) and int(model.state.gold) == gold_before_controls,
		"confirming retreat from pause returns to the map and unlocks the team without battle rewards")
	await _check_deployment_bench(model, page, prov_a)
	page.battle_layer.set_snapshot({"phase": "deploy", "team": 1, "stage_name": Expedition.stage_name_at(0)})
	check(page.battle_layer.team_flag.texture == UIIcons.team_banner(1, 24),
		"ui: Team B deployment shows the Team B flag before combat")
	prov_b.peers.clear()
	prov_a.map_changed.connect(_on_map_observer)
	controller.bind_providers([prov_a, prov_b])
	controller.unbind_provider()
	controller.unbind_provider()
	var before := observed_maps
	prov_a.map_changed.emit(null, [], "")
	check(observed_maps == before + 1 and prov_a.map_changed.get_connections().size() == 1, "rebind and repeated unbind preserve the independent map observer")
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_deployment_bench(model: Model, page: Control, provider: Provider) -> void:
	model.state.camp = 1
	model.state.party = ["knight", "mage"]
	model.state.party_b = ["ranger"]
	for id in ["knight", "ranger", "cleric", "mage"]:
		model.member_by_id(id).talent = {}
	model.member_by_id("rogue").talent = {"hp": 2.0}
	model.set_expedition_party_locked(1, true)
	provider.request_deploy()
	page.focus_team(0)
	await _frames(3)
	var bench_by_id := {}
	for card in page.battle_layer.deploy_bench_row.get_children():
		bench_by_id[card.hero_id] = card
	check(bench_by_id.size() == 2 and bench_by_id.has("knight") and bench_by_id.has("mage")
		and not bench_by_id.has("ranger") and not bench_by_id.has("cleric") and not bench_by_id.has("rogue"),
		"ui: deployment bench lists ONLY current-team members, excluding Team B and unassigned heroes")
	check(bool(bench_by_id.knight.is_deployed) and bool(bench_by_id.mage.is_deployed),
		"ui: active current-team members show as deployed on the walnut bench")
	check(not provider.deploy_bench_hero("cleric", provider._deploy_cells.mage).ok and model.party_of(0) == ["knight", "mage"],
		"model: unassigned heroes cannot be injected through the deployment bench")
	check(provider.recall_deployed_hero("mage").ok and model.party_of(0) == ["knight", "mage"] and not provider._deploy_cells.has("mage"),
		"model: recalling a current-team member stages them off-board while preserving their team membership")
	await _frames(3)
	var mage_card: Button = null
	for card in page.battle_layer.deploy_bench_row.get_children():
		if card.hero_id == "mage":
			mage_card = card
	check(mage_card != null and not mage_card.is_deployed and mage_card._can_quick_deploy,
		"ui: recalled current-team member waits on the bench ready for quick redeploy")
	check(provider.quick_deploy_bench_hero("mage").ok and provider._deploy_cells.has("mage"),
		"model: quick redeploy returns the staged current-team member onto the battlefield")
	provider.cancel_deployment()
	model.set_expedition_party_locked(1, false)
	model.state.camp = 12


func _check_paladin_contact() -> void:
	const PALADIN := "Humans/Knight/Paladin"
	const ARCHON := "Humans/Warlock/Archon"
	var old_save := Expedition.Data.starting_state()
	old_save.slots.cleric = {"archetype": "cleric", "name": "祈师", "visual": PALADIN}
	old_save.roster = [{"id": "cleric", "archetype": "cleric", "level": 7, "gear": 2, "spec": "zeal"}]
	old_save.party = ["cleric"]
	var restored := SaveStore.validate(old_save)
	check(not restored.is_empty() and restored.slots.cleric.visual == PALADIN
		and restored.slots.cleric.archetype == "knight" and restored.roster[0].archetype == "knight"
		and restored.roster[0].level == 7 and restored.roster[0].gear == 2
		and restored.roster[0].spec == "bulwark" and restored.party == ["cleric"]
		and Expedition.Data.slot_hero(restored.slots, "cleric").name == "誓卫",
		"saved Paladin keeps his appearance, level, gear and team while moving to the matching knight branch")
	if restored.is_empty():
		return
	var slots: Dictionary = restored.slots
	var roster := [{"id": "cleric", "archetype": "knight", "level": 1, "gear": 0, "spec": "bulwark"}]
	check(Expedition.Data.visual_of("cleric") == ARCHON
		and Expedition.hero_class_id("cleric", [{"id": "cleric"}]) == "mage",
		"the default cleric appearance is ranged")
	check(Expedition.hero_class_id("cleric", roster, slots) == "tank", "the restored Paladin uses the melee class")
	var attack := Expedition.StatMapper.expedition_definition("knight", roster[0], PALADIN, {"range_add": 1.0})
	check(is_equal_approx(attack.range,.45) and attack.aoe_radius == 0.0 and attack.projectile_speed == 0.0, "reach modifiers never turn the sword thrust into a projectile")
	for index in Expedition.total_stages():
		var map := Expedition.map_of(index)
		var fixed: Array = Expedition.deployable_cells(map).fixed
		if fixed.is_empty():
			continue
		var saved := {"cleric":fixed[0]}
		var spawn := Expedition.preview_deployment_snapshot(index, ["cleric"], roster, saved, slots)
		check(spawn.units[0].cell != fixed[0] and not spawn.units[0].can_fixed and spawn.units[0].class_id == "tank", "old saved high-ground spot falls back to legal melee deployment")
		break
	var run := Expedition.new()
	var start_errors := run.begin(0, ["cleric"], roster, 7, {}, slots)
	check(start_errors.is_empty(), "official expedition accepts the close-combat definition")
	if not start_errors.is_empty():
		return
	var start: Vector2 = _actor_in(run.snapshot().units, "p0").position
	var approached := false
	var melee := false
	var projectile := false
	for tick in 900:
		var before := run.underflows()
		run.tick(1.0/60.0)
		if run.underflows() > before:
			OS.delay_msec(2)
		var snapshot := run.snapshot()
		if snapshot.units.is_empty():
			break
		var actor := _actor_in(snapshot.units, "p0")
		if actor.is_empty():
			break
		approached = approached or actor.position.distance_to(start) > 1.0
		for shot: Dictionary in snapshot.projectiles:
			projectile = projectile or shot.get("source_id","") == "p0"
		for hit: Dictionary in snapshot.hits:
			if hit.source_id == "p0":
				melee = hit.kind == "melee" and actor.position.distance_to(hit.position) < .90
		if melee:
			break
	check(approached and melee and not projectile, "Paladin walks to contact and lands a real melee hit")
	run.close()

	var model := Model.new()
	model.state.slots = slots
	model.state.roster = roster
	model.state.party = ["cleric"]
	var provider := Provider.new(model)
	provider.stage_index = 0
	provider.request_start()
	provider.set_playback_speed(2.0)
	var published := {"preparing": false, "release": false}
	provider.battle_changed.connect(func(snapshot: Dictionary):
		var actor := _actor_in(snapshot.get("units", []), "p0")
		if actor.has("windup_progress") and not snapshot.swings.has("p0"):
			published.preparing = true
		if snapshot.get("swings", {}).has("p0"):
			published.release = true)
	# A tight headless loop can consume the prefill before the worker is scheduled.
	for tick in 450:
		var misses := provider.run.underflows()
		provider.tick(1.0 / 60.0)
		if provider.run.underflows() > misses:
			OS.delay_msec(2)
		if published.release or not provider.run.active():
			break
	check(published.preparing and published.release, "double speed publishes windup and release separately")
	provider.reset_session()


func _actor_in(units: Array, id: String) -> Dictionary:
	for unit: Dictionary in units:
		if unit.id == id:
			return unit
	return {}
