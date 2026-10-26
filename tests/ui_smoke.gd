extends RefCounted
## Real scene/input checks using isolated saves. No player progress is loaded.
const Data = preload("res://scripts/models/game_data.gd")
var app: Control
var ui: Control
var checks := 0
var failures := 0
var keyboard_input := false
## 玩法角色 → 美术卡面。这里**不再手抄一份映射**，直接取 Data.HEROES.visual_id：
## 以前测试里有一份硬编码 bindings，和真实数据漂开后，真实界面全坏了而测试全绿。
var ART := _build_art()


static func _build_art() -> Dictionary:
	var table := {}
	for hero in Data.HEROES:
		table[String(hero.id)] = Data.visual_of(String(hero.id))
	return table


## 视觉绑定已经在生产数据里了，这个子类只剩「换一个干净控制器」的用途。
class VisualModel extends "res://scripts/models/game_model.gd":
	pass


func _install_visual_fixture() -> void:
	var previous = app.controller
	var controller = app.GameController.new(VisualModel.new(), previous.saves, previous.preferences)
	controller.model.restore_state(previous.model.export_state())
	previous.dispose()
	app.controller = controller
	controller.attach_view(ui, false)
	controller.exit_requested.connect(func(): ui.get_tree().quit())
	controller.session_reset.connect(app.expedition_controller.reset_session)
	# 远征 provider 也要跟着换模型，否则结算的奖励会打到已经 dispose 的旧模型上。
	if app.expedition_provider != null:
		app.expedition_provider.model = controller.model
	ui._select_hero("knight")

func _test_unbound_previews() -> void:
	var before: Dictionary = app.controller.model.export_state()
	await click(ui.nav.roster)
	check(ui.roster_cards.size() == 17 and ui.visual_members.size() == Data.HEROES.size(), "residence lists all humans and binds every playable hero")
	check(ui.visual_members.has(ui.selected_visual), "residence opens on a playable member, not on an art-only preview")
	check(not ui.refs.upgrade.disabled and ui.refs.stat_values.hp.text != "—", "the default selection exposes real growth stats")
	var owned := 0
	for visual_id in ui.visual_members:
		if ui.presentation.members[ui.visual_members[visual_id]].owned:
			owned += 1
	# "旅团"页签显示的是**已上阵**人数，开局 2 人（营火 Lv.1 的派遣上限），不等同于已拥有数。
	var deployed: int = ui.presentation.party.size()
	await click(ui.roster_cards["Humans/Warlock/Necromancer"])
	check(ui.refs.upgrade.disabled and ui.refs.party.disabled and ui.refs.hero_skill.text == "—" and ui.refs.stat_values.hp.text == "—", "art-only portraits expose no invented gameplay or recruitment")
	var actor: AnimatedSprite2D = ui.refs.hero_portrait.actor
	var first_frame := actor.frame
	var first_progress := actor.frame_progress
	await ui.get_tree().create_timer(0.18).timeout
	check(actor.is_playing() and (actor.frame != first_frame or actor.frame_progress != first_progress), "residence portrait cycles idle frames")
	await capture("ui-roster-preview.png")
	await click(ui.refs.party_tab)
	check(not ui.refs.roster_empty.visible and ui.refs.roster_count.text == "%d / 17" % deployed, "deployed cards list only the members actually in the party")
	await click(ui.refs.recruit_tab)
	check(ui.refs.roster_count.text == "%d / 17" % (17 - owned), "recruitment lists every human appearance not yet owned")
	await click(ui.roster_cards["Humans/Warlock/Necromancer"])
	check(ui.refs.hero_portrait.visual_id == "Humans/Warlock/Necromancer" and ui.refs.upgrade.disabled, "selecting another preview does not enable prototype recruitment")
	await click(ui.refs.upgrade)
	await capture("ui-recruit-preview.png")
	var original_size: Vector2i = ui.management_window.size
	ui.management_window.size = ui.management_window.min_size
	await frame()
	await click(ui.roster_cards["Humans/Warlock/Necromancer"])
	check_layout("minimum residence with animated cards")
	check(ui.refs.hero_portrait.actor.scale.x > 0, "small-window portrait retains a visible pixel scale")
	await capture("ui-roster-preview-small.png")
	ui.management_window.size = original_size
	await frame()
	await click(ui.refs.members_tab)
	await _test_unbound_equipment()
	await click(ui.nav.expedition)
	await click(ui.expedition.codex_button)
	await frame()
	var gallery = ui.refs.enemy_gallery
	check(gallery.cards.size() == 9, "battle map codex contains all nine monsters")
	for id in gallery.cards:
		await click(gallery.cards[id])
		check(gallery.preview.visual_id == id and gallery.action_picker.item_count == ui.character_library.entries[id].animations.size(), "enemy selection exposes its own actions: " + str(id))
	gallery.filter.select(2)
	gallery.filter.item_selected.emit(2)
	check(gallery.selected.begins_with("Monsters/Undead/") and not gallery.cards["Monsters/Swamp/Bomber"].visible, "enemy category filter updates selection")
	gallery.filter.select(0)
	gallery.filter.item_selected.emit(0)
	await click(gallery.cards["Monsters/Void/Colossus"])
	gallery.action_picker.select(0)
	gallery.action_picker.item_selected.emit(0)
	check(gallery.preview.action == gallery.action_picker.get_selected_metadata(), "enemy action selector plays the chosen animation")
	await click(gallery.replay)
	check(gallery.preview.actor.is_playing(), "enemy replay button restarts its action")
	var drawn_size: Vector2 = gallery.preview.visible_bounds.size * gallery.preview.actor.scale
	check(drawn_size.x <= 160 and drawn_size.y <= 144, "enemy art stays compact in a large window")
	check(gallery.traits.text == "—" and gallery.attribute_rows.get_child(0).text == "—", "enemy details remain blank until a designer supplies data")
	gallery.set_enemy_details({"Monsters/Void/Colossus": {"traits": "Interface test", "attributes": {"Test attribute": "pending"}}})
	check(gallery.traits.text == "Interface test" and gallery.attribute_rows.get_child_count() == 2 and gallery.attribute_rows.get_child(1).text == "pending", "enemy details accept supplied descriptions and attribute rows")
	await click(gallery.cards["Monsters/Swamp/Bomber"])
	check(gallery.traits.text == "—" and gallery.attribute_rows.get_child_count() == 1, "selecting another enemy clears the previous enemy details")
	gallery.set_enemy_details({})
	await click(gallery.cards["Monsters/Void/Colossus"])
	await capture("ui-enemy-gallery.png")
	ui.management_window.size = ui.management_window.min_size
	await frame()
	await click(gallery.cards["Monsters/Void/VoidMage"])
	check(gallery.selected == "Monsters/Void/VoidMage", "small gallery scroll reaches the last enemy")
	check_layout("minimum enemy gallery")
	check(ui.management_window.get_visible_rect().encloses(gallery.preview.get_global_rect()) and ui.management_window.get_visible_rect().encloses(gallery.replay.get_global_rect()), "small gallery keeps the portrait and playback controls on screen")
	check(ui.management_window.get_visible_rect().encloses(gallery.traits.get_global_rect()) and ui.management_window.get_visible_rect().encloses(gallery.attribute_rows.get_global_rect()), "small gallery keeps traits and attributes alongside the portrait")
	await capture("ui-enemy-gallery-small.png")
	ui.management_window.size = original_size
	await frame()
	await click(ui.refs.codex_back)
	await frame()
	check(not gallery.preview.actor.is_playing(), "returning to the map hides the codex and pauses animations")
	ui._return_to_camp()
	check(not ui.refs.hero_portrait.actor.is_playing(), "closed residence pauses its portrait")
	check(app.controller.model.export_state() == before and idle(), "viewing people and enemy animations cannot modify gameplay or start combat")

func _test_expedition_flow() -> void:
	await click(ui.nav.expedition)
	var page = ui.expedition
	var provider = app.expedition_provider
	provider.auto_repeat = false
	var restore: Dictionary = app.controller.model.export_state()
	var pins: Array = page.map_view.markers
	check(pins.size() >= 3, "the map carries one pin per stage once the module is connected")
	var before_gold := int(app.controller.model.state.gold)
	await click(pins[0])
	check(page.stage_summary.text.begins_with("林道巡逻"), "clicking a pin selects that stage")
	check(not page.start_button.disabled, "start unlocks once a stage and a party exist")
	await click(page.start_button)
	check(page.battle_view.visible and not page.map_view.visible, "departing swaps the map for the battle board")
	check(page.battle_view.snapshot.get("units", []).size() > 0, "the battle board receives units to draw")
	# 贴图动画：每个单位都应该绑到 SpriteFrames，而不是退回占位方块。
	check(page.battle_view._sprites.size() == page.battle_view.snapshot.units.size(),
		"every expedition unit is drawn with its animation sprite instead of a placeholder block")
	check(page.hud.visible and page.wave_label.text.begins_with("第 1/"),
		"the wave counter shows which wave is being fought")
	check(page.wave_bar.value >= 0.0 and page.wave_bar.value < 100.0,
		"the stage progress bar starts near zero and fills as the run advances")
	check(not page.settle_panel.visible, "no settlement panel before the run ends")
	# 打几秒就把战场截下来：结束时的截图看不出战斗中单位和血条对不对得上。
	for i in range(60 * 6):
		provider.tick(1.0 / 60.0)
	await capture("ui-expedition-battle.png")
	var guard := 0
	while provider.run.active() and guard < 60 * 400:
		provider.tick(1.0 / 60.0)
		guard += 1
	check(not provider.run.active(), "the run reaches a verdict")
	var verdict: String = page.status.text
	check(verdict.contains("胜利") or verdict.contains("未能通过"), "the verdict is reported to the player")
	check(verdict.contains("胜利") and int(app.controller.model.state.gold) > before_gold,
		"a cleared stage pays its reward into the save")
	check(page.settle_panel.visible and page.settle_title.text == "远征胜利",
		"winning raises a settlement panel over the board")
	check(page.settle_loot.visible and page.settle_loot.text.contains("金币"),
		"the settlement panel lists the payout")
	check(not page.hud.visible, "the settlement panel replaces the wave HUD instead of stacking on it")
	check(page.wave_bar.value == 100.0, "the progress bar reaches the end when the run is over")
	await capture("ui-expedition-settlement.png")
	provider.return_to_map()
	check(not page.battle_view.visible and page.map_view.visible, "after the verdict the map comes back")
	check(not page.settle_panel.visible, "returning to the map closes the settlement panel")

	# 打一半中止：HUD 上必须有出口，点了就回地图，还能立刻改选别的关。
	await click(page.start_button)
	check(page.battle_view.visible and page.hud.visible, "a new run shows the battle board and its HUD again")
	check(page.abort_button != null and page.abort_button.visible, "the HUD offers a way out of a running expedition")
	for i in range(120):
		provider.tick(1.0 / 60.0)
	await click(page.abort_button)
	check(not provider.run.active(), "aborting stops the run instead of letting it finish")
	check(page.map_view.visible and not page.battle_view.visible, "aborting puts the map back so another stage can be picked")
	check(not page.hud.visible, "the wave HUD disappears with the battle")
	await click(pins[1] if pins.size() > 1 else pins[0])
	check(page.stage_summary.text.begins_with("隘口遭遇") or page.stage_summary.text.begins_with("林道巡逻"),
		"another stage can be selected right after aborting")
	# 远征奖励会打乱后面"升级恰好扣 40 金币"这类精确断言，测完把存档状态还原。
	app.controller.model.restore_state(restore)
	app.controller.refresh()


func _test_unbound_equipment() -> void:
	var before: Dictionary = app.controller.model.export_state()
	var selected: String = ui.selected_visual
	await click(ui.refs.equipment)
	check(ui.active_page == "forge" and ui.forge_cards.size() == 17, "equipment entrance shows all 17 human appearances")
	check(ui.refs.forge_portrait.visual_id == selected and ui.refs.forge_title.text == ui.character_library.title(selected), "equipment opens the same selected character as residence")
	check(ui.refs.forge.disabled and ui.refs.forge_stats.text == "属性\n—" and ui.refs.forge_preview.text.is_empty(), "unbound equipment shows neither prototype stats nor upgrade costs")
	await click(ui.forge_cards["Humans/Knight/Cavalry"])
	check(ui.refs.forge_portrait.visual_id == "Humans/Knight/Cavalry" and ui.refs.forge_portrait.actor.is_playing(), "equipment card selects an animated pixel portrait")
	await click(ui.refs.forge)
	ui._forge_selected()
	check(app.controller.model.export_state() == before, "unbound equipment cannot consume resources or upgrade a stale prototype member")
	await capture("ui-equipment-preview.png")
	var original_size: Vector2i = ui.management_window.size
	ui.management_window.size = ui.management_window.min_size
	await frame()
	await click(ui.forge_cards["Humans/Warlock/Warlock"])
	check(ui.selected_visual == "Humans/Warlock/Warlock", "small equipment list scroll reaches its final character")
	ui.refs.forge_scroll.scroll_vertical = 0
	await frame()
	check_layout("minimum equipment gallery")
	await capture("ui-equipment-preview-small.png")
	ui.management_window.size = original_size
	await frame()
	await click(ui.refs.forge_back)
	check(ui.active_page == "roster" and ui.refs.hero_portrait.visual_id == "Humans/Warlock/Warlock", "returning from equipment keeps the selected character")
	check(not ui.refs.forge_portrait.actor.is_playing(), "hidden equipment portrait pauses")

func idle() -> bool:
	return not app.controller.model.running and not app.controller.model.battle_started and app.controller.model.allies.is_empty() and app.controller.model.enemies.is_empty()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("UI FAILED: " + description)
	else:
		print("PASS: " + description)

func frame() -> void:
	await ui.get_tree().process_frame
	await ui.get_tree().process_frame

func click(button: Control, wait_after := true) -> void:
	var ancestor := button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(button)
		ancestor = ancestor.get_parent()
	await frame()
	var viewport := button.get_viewport()
	var position := button.get_global_rect().get_center()
	if keyboard_input:
		# Explicit alternate mode for a desktop obscured by other applications. It
		# verifies real focus/key handling but does not claim native mouse coverage.
		if button.mouse_default_cursor_shape == Control.CURSOR_MOVE:
			var drag_press := InputEventMouseButton.new()
			drag_press.button_index = MOUSE_BUTTON_LEFT
			drag_press.pressed = true
			button.gui_input.emit(drag_press)
		elif button is BaseButton:
			if button.disabled or button.focus_mode == Control.FOCUS_NONE:
				return
			button.grab_focus()
			var accept := InputEventKey.new()
			accept.window_id = button.get_window().get_window_id()
			accept.keycode = KEY_SPACE
			accept.pressed = true
			viewport.push_input(accept)
			accept = accept.duplicate()
			accept.pressed = false
			viewport.push_input(accept)
		else:
			var drag_press := InputEventMouseButton.new()
			drag_press.button_index = MOUSE_BUTTON_LEFT
			drag_press.pressed = true
			button.gui_input.emit(drag_press)
		if wait_after:
			await frame()
		return
	if DisplayServer.get_name() != "headless":
		# Native activation and WM_MOUSEENTER arrive asynchronously. Moving the cursor
		# only within the tested game windows lets Godot route hit testing correctly.
		button.get_window().grab_focus()
		await ui.get_tree().create_timer(0.16).timeout
		viewport.warp_mouse(position)
		await ui.get_tree().create_timer(0.08).timeout
		# An OS focus/mouse-enter transition may outlive one frame after resize.
		for attempt in range(4):
			if viewport.gui_get_hovered_control() != null:
				break
			button.get_window().grab_focus()
			viewport.warp_mouse(position + Vector2(2, 0))
			await ui.get_tree().create_timer(0.08).timeout
			viewport.warp_mouse(position)
			await ui.get_tree().create_timer(0.08).timeout
	var motion := InputEventMouseMotion.new()
	motion.window_id = button.get_window().get_window_id()
	motion.position = position
	viewport.push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.window_id = button.get_window().get_window_id()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = true
	viewport.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	viewport.push_input(event, true)
	if wait_after:
		await frame()

func key(code: Key) -> void:
	var viewport: Viewport = active_viewport()
	var event := InputEventKey.new()
	event.window_id = viewport.get_window_id()
	event.keycode = code
	event.pressed = true
	viewport.push_input(event)
	event = event.duplicate()
	event.pressed = false
	viewport.push_input(event)
	await frame()

func active_viewport() -> Viewport:
	if ui.dialog_window.visible:
		return ui.dialog_window
	return ui.management_window if ui.management_window.visible else ui.get_window()

func run(shell: Control) -> void:
	app = shell
	ui = app.view
	keyboard_input = OS.get_cmdline_user_args().has("--keyboard-smoke")
	app.set_process(false)
	await frame()
	if OS.get_cmdline_user_args().has("--quick-exit-only"):
		await _test_successful_exit(OS.get_cmdline_user_args().has("--exit-floating"))
		return
	if OS.get_cmdline_user_args().has("--floating-only"):
		await _test_floating()
		print("FLOATING_SMOKE_COMPLETE input=%s checks=%d failures=%d" % ["keyboard" if keyboard_input else "native_mouse", checks, failures])
		ui.get_tree().quit(failures)
		return
	if OS.get_cmdline_user_args().has("--layout-only"):
		await _test_adaptive_windows(false)
		print("LAYOUT_ONLY_COMPLETE checks=%d failures=%d (native mouse interactions not tested)" % [checks, failures])
		ui.get_tree().quit(failures)
		return
	if OS.get_cmdline_user_args().has("--pin-only"):
		await _test_pinned_input()
		print("PIN_SMOKE_COMPLETE checks=%d failures=%d" % [checks, failures])
		ui.get_tree().quit(failures)
		return
	if DisplayServer.get_name() == "headless":
		ui.get_viewport().notify_mouse_entered()
	await _test_unbound_previews()
	if OS.get_cmdline_user_args().has("--portraits-only"):
		print("PORTRAITS_SMOKE_COMPLETE input=%s checks=%d failures=%d" % ["keyboard" if keyboard_input else "native_mouse", checks, failures])
		ui.get_tree().quit(failures)
		return
	_install_visual_fixture()
	check(idle(), "startup shows preparation without constructing a battle")
	check(not ui.management_window.visible and ui.refs.dock.visible, "startup shows only the dock native window")
	check(ui.get_window().content_scale_size.y in [152, 184], "dock uses compact or regular strip height, never a full-screen canvas")
	if DisplayServer.get_name() != "headless":
		check(ui.get_window().borderless, "native dock has no OS border")
	else:
		print("SKIP native border and stacking assertions: headless display has no OS window flags")
	check(not ui.get_window().gui_embed_subwindows, "native subwindows are enabled")
	check(ui.camp_dock.scenery.visible and ui.camp_dock.scenery.distant.size() == 3 and ui.camp_dock.scenery.tree != null, "normal game startup displays the supplied scenery assets")
	check(ui.camp_dock.scenery.mouse_filter == Control.MOUSE_FILTER_IGNORE and ui.camp_dock.scenery.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "camp scenery remains crisp and cannot intercept facility clicks")
	var facility_art_ready := true
	for facility in [ui.nav.roster, ui.nav.forge, ui.nav.camp, ui.nav.pvp]:
		facility_art_ready = facility_art_ready and facility.pieces.size() >= 2
		for piece in facility.pieces:
			facility_art_ready = facility_art_ready and piece[0] is AtlasTexture and piece[0].resource_path.begins_with("res://assets/backgrounds/godot/")
	check(facility_art_ready, "all four camp entrances compose the team's supplied building textures")
	ui.nav.roster.artwork = ui.nav.forge.pieces[1][0]
	check(ui.nav.roster.piece_rects().size() == 1, "existing single-texture facility handoff replaces the default group")
	ui.nav.roster.artwork = null
	check(ui.nav.roster.piece_rects().size() > 1, "clearing a facility override restores its building group")
	ui.camp_dock.set_background(ui.camp_dock.scenery.distant[0])
	check(not ui.camp_dock.scenery.visible and not ui.camp_dock.foreground_scenery.visible, "a supplied replacement background takes precedence over default scenery")
	ui.camp_dock.set_background(null)
	check(ui.camp_dock.scenery.visible and ui.camp_dock.foreground_scenery.visible, "clearing a replacement restores the default camp scenery")
	await _test_uniform_camp_scale()
	var dock_size := ui.get_window().size
	var dock_position := ui.get_window().position
	await capture("ui-home.png")
	check(ui.expedition.stage_summary.text == "尚未选择关卡" and ui.expedition.team_summary.text == "尚未选择队伍",
		"a fresh session shows no stage picked and no team confirmed")
	check(ui.expedition.maintenance_banner.visible, "the expedition page states why the stages are closed this build")
	check(not ui.expedition.provider_available and ui.expedition.stage_button.disabled and ui.expedition.team_button.disabled,
		"with the PvE core still being merged, stage and team cannot be picked")
	check(ui.expedition.start_button.disabled, "start stays locked while the module is closed")
	app._process(20.0)
	check(idle() and app.controller.model.state.wins == 0 and app.controller.model.combat_clock == 0, "waiting in the shell never advances or rewards combat")
	app.controller.model.state = Data.starting_state()
	app.controller.refresh()
	if Data.EXPEDITION_ENABLED:
		await _test_expedition_flow()
	app.controller.model.camp_clock = 0.0
	app.controller.refresh()
	await click(ui.nav.roster)
	check(ui.active_page == "roster" and ui.pages.roster.visible, "facility navigation opens roster")
	check(ui.management_window.visible and not ui.management_window.is_embedded(), "residence opens as a native window outside the dock")
	if DisplayServer.get_name() != "headless":
		check(ui.management_window.get_window_id() != DisplayServer.INVALID_WINDOW_ID and ui.management_window.get_window_id() != ui.get_window().get_window_id(), "dock and residence have distinct valid OS window ids")
		check(ui.management_window.position.y + ui.management_window.size.y <= dock_position.y, "management is positioned above the dock without enlarging it")
	var management_position: Vector2i = ui.management_window.position
	ui.management_window.position += Vector2i(20, 10)
	await frame()
	check(ui.get_window().position == dock_position and ui.get_window().size == dock_size, "moving management leaves dock position and size unchanged")
	ui.management_window.position = management_position
	await click(ui.refs.party_tab)
	check(ui.roster_filter == 2 and not ui.roster_cards[ART.mage].visible, "residence tab filters to deployed members")
	await click(ui.refs.recruit_tab)
	check(ui.roster_filter == 3 and ui.roster_cards[ART.mage].visible, "residence recruitment tab reveals available members")
	await click(ui.refs.members_tab)
	await click(ui.refs.close_window)
	check(not ui.management_window.visible and ui.refs.dock.visible, "close removes native residence window and leaves only dock")
	if DisplayServer.get_name() != "headless":
		check(ui.management_window.get_window_id() == DisplayServer.INVALID_WINDOW_ID, "closed management window no longer owns a native drawing surface")
	check(ui.get_window().size == dock_size and ui.get_window().position == dock_position, "closing management leaves no expanded root window")
	await click(ui.nav.roster)
	check(ui.management_window.position == management_position, "reopening preserves management position")
	await key(KEY_ESCAPE)
	check(not ui.management_window.visible and not ui.modal.visible, "escape from management viewport closes its native window")
	ui.show_offline()
	check(ui.dialog_window.visible and not ui.management_window.visible, "dock-only confirmation opens independently without a blank management window")
	await key(KEY_ESCAPE)
	check(not ui.dialog_window.visible and not ui.management_window.visible, "closing standalone confirmation returns to dock only")
	await click(ui.nav.roster)
	await click(ui.refs.upgrade)
	check(app.controller.model.member_by_id("knight").level == 2 and app.controller.model.state.gold == 120, "upgrade button charges shown cost once")
	app.controller.model.state.gold = 0
	app.controller.refresh()
	check(ui.refs.upgrade.disabled and ui.refs.hero_reason.text.contains("还差"), "unaffordable upgrade has disabled state and reason")
	await click(ui.refs.upgrade)
	check(app.controller.model.member_by_id("knight").level == 2, "disabled upgrade cannot spend or level")
	ui.refs.search.grab_focus()
	await key(KEY_SPACE)
	check(not app.controller.model.running, "typing space does not resume combat")
	ui.refs.search.text = "不存在的成员"
	ui.refs.search.text_changed.emit(ui.refs.search.text)
	check(ui.refs.roster_empty.visible and not ui.roster_cards[ART.knight].visible, "search renders an empty state")
	ui.refs.search.text = "法师"
	ui.refs.search.text_changed.emit(ui.refs.search.text)
	check(ui.roster_cards[ART.mage].visible and not ui.roster_cards[ART.knight].visible, "search filters by job")
	ui.refs.search.text = ""
	ui.refs.search.text_changed.emit("")
	ui.refs.filter.select(3)
	ui.refs.filter.item_selected.emit(3)
	check(ui.roster_cards[ART.mage].visible and not ui.roster_cards[ART.knight].visible, "recruitment filter shows unowned members")
	ui.refs.filter.select(0)
	ui.refs.filter.item_selected.emit(0)
	# 法师挂在"露米 Lv.8"后面（职业锁），把门槛推上去这条招募路径才走得通。
	# 营火推到 Lv.8：派遣上限 4、职业上限 5——否则第 4 种职业会被容量挡住，
	# 下面的"满编 4 人"也就走不到。
	app.controller.model.member_by_id("cleric").level = 8
	app.controller.model.state.camp = 8
	if not app.controller.model.state.party.has("cleric"):
		app.controller.model.state.party.append("cleric")
	app.controller.model.state.gold = 2000
	app.controller.model.state.wood = 100
	app.controller.refresh()
	await click(ui.roster_cards[ART.mage])
	await click(ui.refs.upgrade)
	check(not app.controller.model.member_by_id("mage").is_empty(), "recruit action updates selected detail")
	await click(ui.refs.party)
	check(ui.modal.visible and not app.controller.model.state.party.has("mage"), "party change waits for confirmation")
	await key(KEY_SPACE)
	check(not app.controller.model.running and not app.controller.model.state.party.has("mage"), "space in dialog never changes battle or party")
	# Keyboard activation may dismiss the cancel button, but must never deploy.
	if not ui.modal.visible:
		await click(ui.refs.party)
	await click(ui.refs.modal_cancel)
	check(not app.controller.model.state.party.has("mage"), "cancel leaves party unchanged")
	await click(ui.refs.party)
	await click(ui.refs.modal_ok)
	check(app.controller.model.state.party.has("mage") and app.controller.model.state.party.size() == 4, "confirmation deploys fourth member")
	check(idle(), "confirming member changes does not initialize battle")
	# 刺客挂在"莱恩 Lv.5"后面：推上去之后下面这条"队伍已满"才走得到招募这一步。
	app.controller.model.member_by_id("knight").level = 5
	app.controller.refresh()
	await click(ui.roster_cards[ART.rogue])
	await click(ui.refs.upgrade)
	check(ui.refs.party.disabled and ui.refs.hero_reason.text.contains("最多派出"), "full team prevents another deployment")
	await click(ui.nav.forge)
	await click(ui.forge_cards[ART.ranger])
	var wood: int = app.controller.model.state.wood
	# 强化要同时付金币与材料，先把金币补够，断言才不受前面流程花掉多少影响。
	app.controller.model.state.gold = 500
	app.controller.refresh()
	var forge_gold: int = app.controller.model.state.gold
	await click(ui.refs.forge)
	check(app.controller.model.member_by_id("ranger").gear == 1 and app.controller.model.state.wood == wood - 90,
		"forge button charges wood and updates gear")
	check(app.controller.model.state.gold == forge_gold - 40, "forge button also charges gold")
	await click(ui.nav.camp)
	# 营火扩建从 Lv.2 起还要铁锭（守卫那条材料线）。
	# 三种资源都补足，避免前面的强化把木材/金币花光后这里变成"资源不够"而不是"按钮可用"。
	app.controller.model.state.materials.iron = 60
	app.controller.model.state.wood = 500
	app.controller.model.state.gold = 500
	app.controller.refresh()
	await click(ui.refs.camp_upgrade)
	check(app.controller.model.state.camp == 9, "camp button expands camp")
	ui.show_offline()
	var gold: int = app.controller.model.state.gold
	ui._close_modal()
	ui.show_offline()
	ui._close_modal()
	check(app.controller.model.state.gold == gold, "opening offline record never awards twice")
	await click(ui.nav.expedition)
	await capture("ui-expedition-maintenance.png")
	await key(KEY_SPACE)
	check(idle(), "space cannot bypass expedition preparation")
	# Isolated mock module verifies only UI event wiring, never gameplay.
	var requests: Array[String] = []
	var stage_handler := func(): requests.append("stage")
	var team_handler := func(): requests.append("team")
	var start_handler := func(): requests.append("start")
	ui.expedition.stage_selection_requested.connect(stage_handler)
	ui.expedition.team_selection_requested.connect(team_handler)
	ui.expedition.start_requested.connect(start_handler)
	ui.expedition.set_provider_available(true)
	ui.expedition.reset_preparation()
	var map_requests: Array[String] = []
	var location_handler := func(id: String): map_requests.append(id)
	ui.expedition.stage_location_requested.connect(location_handler)
	var map_image := Image.create(400, 200, false, Image.FORMAT_RGBA8)
	map_image.fill(Color("d8dfc5"))
	ui.expedition.set_map(ImageTexture.create_from_image(map_image), [
		{"id": "test-open", "label": "Test stage", "position": Vector2(0.3, 0.6), "available": true},
		{"id": "test-locked", "label": "Locked", "position": Vector2(1, 1), "available": false}])
	await frame()
	var map_view = ui.expedition.map_view
	check(is_equal_approx(map_view.map_rect.size.x / map_view.map_rect.size.y, 2.0), "map background retains its aspect ratio")
	await click(map_view.markers[0])
	await click(map_view.markers[1])
	check(map_requests == ["test-open"] and idle(), "map marker forwards a stage request while locked locations and combat remain inactive")
	check(Rect2(Vector2.ZERO, map_view.size).encloses(map_view.markers[1].get_rect()), "edge map marker remains fully inside the map")
	ui.expedition.stage_location_requested.disconnect(location_handler)
	await click(ui.expedition.stage_button)
	await click(ui.expedition.team_button)
	check(requests == ["stage", "team"] and idle(), "selection buttons only dispatch requests to the PvE module")
	ui.expedition.set_preparation("测试关卡", "尚未选择队伍", false, "请选择队伍")
	await click(ui.expedition.start_button)
	check(requests.size() == 2 and ui.expedition.start_button.disabled, "incomplete preparation cannot dispatch start")
	ui.expedition.set_preparation("测试关卡", "测试队伍", true, "准备完成")
	check(requests.size() == 2 and idle(), "valid selection does not automatically start")
	await click(ui.expedition.codex_button)
	await click(ui.refs.codex_back)
	check(ui.expedition.stage_summary.text == "测试关卡" and not ui.expedition.start_button.disabled and map_view.markers.size() == 2, "opening and closing the codex preserves the prepared expedition and map")
	await click(ui.expedition.start_button)
	await click(ui.expedition.start_button)
	check(requests == ["stage", "team", "start"] and idle(), "explicit start emits once and does not run the legacy battle")
	ui.expedition.stage_selection_requested.disconnect(stage_handler)
	ui.expedition.team_selection_requested.disconnect(team_handler)
	ui.expedition.start_requested.disconnect(start_handler)
	ui.expedition.set_provider_available(false)
	ui._show_help()
	await click(ui.nav.camp)
	check(ui.active_page == "expedition" and ui.modal.visible, "dialog blocks clicks on underlying navigation")
	await key(KEY_TAB)
	check(ui.modal.is_ancestor_of(ui.dialog_window.gui_get_focus_owner()), "tab focus remains inside confirmation viewport")
	await key(KEY_2)
	check(ui.active_page == "expedition", "page shortcut is blocked while dialog is open")
	await key(KEY_ESCAPE)
	await click(ui.nav.pvp)
	check(ui.refs.create_room.disabled and ui.refs.join_room.disabled, "unavailable network buttons do not simulate success")
	await click(ui.nav.settings)
	await click(ui.refs.motion)
	check(ui.refs.motion.button_pressed and not ui.refs.hero_portrait.motion_enabled, "reduce motion reaches character previews")
	await click(ui.nav.roster)
	check(not ui.refs.hero_portrait.actor.is_playing(), "reduced-motion portrait remains paused when opened")
	await click(ui.nav.forge)
	check(not ui.refs.forge_portrait.actor.is_playing() and not ui.forge_cards[ui.selected_visual].preview.actor.is_playing(), "reduced motion pauses equipment portrait and cards")
	await click(ui.nav.settings)
	await click(ui.refs.motion)
	await click(ui.nav.roster)
	check(ui.refs.hero_portrait.actor.is_playing(), "portrait resumes when reduce motion is disabled")
	await click(ui.nav.settings)
	await click(ui.refs.pinned)
	check(ui.window_mode.pinned, "pin setting reaches window controller")
	if DisplayServer.get_name() != "headless":
		check(ui.management_window.always_on_top and ui.get_window().always_on_top, "management pin preference does not unpin the dock")
	var config := ConfigFile.new()
	check(config.load(app.controller.preferences.path) == OK and config.get_value("display", "pinned") == true, "display preference persists separately")
	await _test_pinned_input()
	ui._confirm_new_game()
	await key(KEY_ESCAPE)
	check(not ui.modal.visible and app.controller.model.state.camp == 9, "escape cancels destructive reset")
	app.controller.saves.writable = false
	check(not app.controller.save(true) and ui.refs.save_status.text.contains("保存失败"), "save failures are visible")
	app.controller.new_game()
	check(app.controller.model.state.camp == 9, "protected save blocks reset")
	app.controller.saves.writable = true
	check(app.controller.save(true) and not app.controller.saves.read().is_empty(), "save can be read back")
	ui._confirm_new_game()
	await click(ui.refs.modal_ok)
	check(app.controller.model.state.camp == 1 and app.controller.model.state.roster.size() == 3 and ui.active_page == "expedition", "confirmed new game resets UI and progression")
	check(idle() and ui.expedition.start_button.disabled, "new game returns to preparation without starting battle")
	var backup_found := false
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with(app.controller.saves.path.get_file() + ".before-reset-"):
			var backup = app.SaveStore.new("user://" + file).read()
			backup_found = not backup.is_empty() and int(backup.camp) == 9
	check(backup_found, "reset keeps independent old-progress backup")
	# 开发测试按钮：重置之后「恢复」必须真的可用，而且点下去进度要回来。
	# 这条是用户明确要的闭环——重置 → 确定 → 被重置的进度能取回。
	check(ui.restore_available and not ui.refs.restore_progress.disabled,
		"the dev restore button lights up once a reset backup exists")
	ui._confirm_restore()
	check(ui.modal.visible, "restore asks for confirmation before overwriting")
	await click(ui.refs.modal_ok)
	check(app.controller.model.state.camp == 9 and app.controller.model.state.roster.size() == 5,
		"restore brings the pre-reset camp and roster back (camp=%d roster=%d)" % [
			int(app.controller.model.state.camp), app.controller.model.state.roster.size()])
	# 恢复本身也可回退：再重置一次，回到干净状态继续后面的界面检查。
	ui._confirm_reset()
	await click(ui.refs.modal_ok)
	check(app.controller.model.state.camp == 1, "a second reset still lands on a clean start")
	# Stable display fixture, separate from the player's file.
	app.controller.model.state.gold = 1240
	app.controller.model.state.wood = 180
	app.controller.refresh()
	for page in ui.PAGE_NAMES:
		await click(ui.nav[page])
		app._process(0.0)
		check(ui.active_page == page, "page navigation: " + page)
		await capture("ui-" + page + ".png")
		check_layout(page)
	ui._show_help()
	await capture("ui-help.png")
	check_layout("help dialog")
	ui._close_modal()
	ui._navigate("roster")
	await click(ui.refs.close_window)
	check(not ui.management_window.visible and ui.refs.dock.visible, "close button hides only management native window")
	await capture("prototype-desktop.png")
	check_layout("desktop")
	await click(ui.nav.roster)
	check(ui.management_window.visible and ui.active_page == "roster", "facility directly opens management without a duplicate open-panel button")
	ui.management_window.close_requested.emit()
	await frame()
	check(not ui.management_window.visible and ui.is_inside_tree(), "OS management close keeps game and dock running")
	var gold_before: int = app.controller.model.state.gold
	app._process(5.0)
	check(app.controller.model.state.gold == gold_before + 1 and idle(), "camp keeps producing after management closes without starting combat")
	await click(ui.nav.forge)
	check(ui.active_page == "forge" and ui.management_window.visible, "facility reopens the correct independent panel")
	await click(ui.refs.home)
	check(not ui.management_window.visible, "camp button closes management native window")
	check(ui.get_window().size == dock_size and ui.get_window().position == dock_position, "dock remains unchanged through all open and close operations")
	check(idle(), "window and page changes cannot start battle")
	await _test_floating()
	if DisplayServer.get_name() != "headless":
		ui.window_mode.set_scale(1.0)
		ui.management_window.size = Vector2i(980, 500)
		await frame()
		for page in ui.PAGE_NAMES:
			ui._navigate(page)
			await frame()
			check_layout("small " + page)
			if page == "roster":
				await capture("ui-small-roster.png")
		await capture("ui-small-settings.png")
		ui.management_window.size = Vector2i(1120, 556)
		await _test_adaptive_windows()
	ui._navigate("expedition")
	await capture("prototype-normal.png")
	print("UI_SMOKE_COMPLETE input=%s checks=%d failures=%d" % ["keyboard" if keyboard_input else "native_mouse", checks, failures])
	ui.get_tree().quit(failures)

func _test_floating() -> void:
	ui._return_to_camp()
	var window := ui.get_window()
	var original_position := window.position
	var original_size := window.size
	var root_id := window.get_window_id()
	var drag_targets: Array = []
	ui.window_mode.drag_handler = func(target): drag_targets.append(target)
	await click(ui.refs.dock_drag)
	check(drag_targets.size() == 1 and drag_targets[0] == window and not ui.window_mode.dock_anchored, "right-side move button routes native drag to the resident window")
	check(ui.refs.dock_drag.tooltip_text.is_empty(), "move button does not display drag instruction tooltips")
	check(ui.refs.dock_drag.get_global_rect().position.x > ui.nav.pvp.get_global_rect().end.x, "window controls stay to the right of camp facilities")
	await _test_exit_failure(ui.refs.quit)
	await capture("ui-camp-controls.png")
	var usable: Rect2i = ui.window_mode._usable(ui.window_mode._screen(window))
	window.position = ui.WindowMode.Layout.clamp_position(original_position + Vector2i(20, -80), window.size, usable)
	var moved_camp := window.position
	ui.window_mode.tick(0.6)
	check(window.position == moved_camp and moved_camp != original_position, "moved camp stays put through display polling")
	await click(ui.nav.roster)
	await click(ui.refs.compact_dock)
	check(ui.window_mode.compact and ui.floating_status.visible and not ui.refs.dock.visible and not ui.management_window.visible, "collapse leaves only the floating status window")
	check(window.get_window_id() == root_id and window.content_scale_size == Vector2i(360, 208), "floating mode shrinks the native root surface, leaving no invisible strip")
	check(ui.floating_status.heading.text == "营地休整" and ui.floating_status.detail.text.contains("编队"), "idle floating view shows camp and party status")
	check_layout("floating idle")
	await capture("ui-floating-idle.png")
	await click(ui.floating_status.drag_handle)
	check(drag_targets.size() == 2 and drag_targets[1] == window and ui.floating_status.drag_handle.tooltip_text.is_empty(), "floating right-side move button routes drag without instructional tooltips")
	await _test_exit_failure(ui.floating_status.quit_button)
	window.position = ui.WindowMode.Layout.clamp_position(window.position + Vector2i(-70, -50), window.size, usable)
	var moved_floating := window.position
	ui.window_mode.tick(0.6)
	check(window.position == moved_floating, "floating window does not snap back during polling")
	ui.floating_status.set_activity("正在作战 · 测试状态", "第 2 波 / 共 5 波 · 由远征模块提供", 0.4)
	check(ui.floating_status.heading.text.begins_with("正在作战") and ui.floating_status.progress.value == 40.0, "provider supplies battle text and measured progress")
	var gold_before: int = app.controller.model.state.gold
	app.controller.model.camp_clock = 0.0
	app._process(5.0)
	check(app.controller.model.state.gold == gold_before + 1 and ui.floating_status.heading.text.begins_with("正在作战"), "camp production continues without overwriting activity status")
	check(idle(), "displaying an activity snapshot cannot start combat")
	await capture("ui-floating-activity.png")
	ui.floating_status.set_activity("远征进行中", "模块没有提供进度")
	check(not ui.floating_status.progress.visible and ui.floating_status.progress_label.text == "进行中", "unknown progress is not fabricated")
	ui.floating_status.clear_activity()
	check(ui.floating_status.heading.text == "营地休整" and ui.floating_status.progress.visible, "clearing activity restores the latest camp display")
	await click(ui.floating_status.expedition_button)
	check(ui.management_window.visible and ui.active_page == "expedition" and ui.window_mode.compact, "floating expedition entry opens preparation while keeping the small window")
	await key(KEY_ESCAPE)
	check(not ui.management_window.visible and ui.floating_status.visible and idle(), "closing preparation returns to floating idle without combat")
	ui._show_help()
	await click(ui.floating_status.expand_button)
	check(ui.modal.visible and ui.window_mode.compact, "confirmation blocks expanding the resident window")
	await key(KEY_ESCAPE)
	check(window.gui_get_focus_owner() == ui.floating_status.expand_button, "closing confirmation restores focus to the visible floating controls")
	ui._save_settings()
	var config := ConfigFile.new()
	config.load(app.controller.preferences.path)
	var preferences: Dictionary = config.get_value("display", "dock", {})
	check(preferences.get("compact") == true and preferences.positions.floating == moved_floating and preferences.positions.camp == moved_camp, "mode and both positions persist independently of gameplay")
	await click(ui.floating_status.expand_button)
	check(not ui.window_mode.compact and ui.refs.dock.visible and window.position == moved_camp and window.size == original_size, "expand restores the moved camp's original size and position")
	await click(ui.refs.compact_dock)
	check(window.position == moved_floating, "repeated collapse restores the floating position")
	await click(ui.floating_status.settings_button)
	check(ui.management_window.visible and ui.active_page == "settings", "floating settings entry remains reachable")
	ui._return_to_camp()
	ui._set_compact(false)
	ui.window_mode.restore_dock_preferences(preferences)
	ui._sync_dock_mode()
	check(ui.window_mode.compact and ui.floating_status.visible and window.position == moved_floating, "loading display preferences restores floating mode and position")
	ui.window_mode.restore_dock_preferences({"compact": true, "anchored": false, "positions": {"floating": Vector2i(-50000, -50000)}})
	check(usable.encloses(Rect2i(window.position, window.size)), "obsolete monitor coordinates recover to an accessible floating window")
	ui.window_mode.drag_handler = Callable()
	ui._set_compact(false)
	ui.window_mode.reset_layout()
	await _test_concealed()

func _test_concealed() -> void:
	ui._return_to_camp()
	await frame()
	var window := ui.get_window()
	var original_size := window.size
	var original_position := window.position
	var middle: float = (ui.refs.home.get_global_rect().get_center().x + ui.nav.expedition.get_global_rect().get_center().x) / 2.0
	check(absf(middle - window.content_scale_size.x / 2.0) <= 1.0 and ui.refs.home.position.y == 0.0, "CAMP and BATTLE attach to the top centre of the scene")
	check(ui.refs.gold.position.y < 32 and ui.refs.gold.position.x > ui.nav.expedition.get_global_rect().end.x, "resources sit at the upper right outside the scene")
	# 顶栏必须四项齐全：金币 / 木材 / 铁锭 / 秘银，且从左到右不重叠。
	var strip := [ui.refs.gold, ui.refs.wood, ui.refs.iron, ui.refs.metals]
	var ordered := true
	for i in range(1, strip.size()):
		if strip[i].position.x <= strip[i - 1].position.x:
			ordered = false
	check(ordered and ui.refs.metal_icon.position.x > ui.refs.iron_icon.position.x,
		"the resource strip orders gold, wood, iron and mithril left to right")
	check(ui.refs.iron.visible and ui.refs.metals.visible
		and ui.refs.iron.text == ui._number(app.controller.model.material_amount("iron"))
		and ui.refs.metals.text == ui._number(int(app.controller.model.state.metals)),
		"the resource strip shows iron and mithril values from the model")
	check(ui.refs.hide_dock.position.x < ui.nav.roster.position.x, "eye control sits in the left edge rail")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var pixels := window.get_texture().get_image()
		check(pixels.get_pixel(pixels.get_width() / 3, 2).a == 0.0, "top gaps remain transparent instead of drawing a rectangular background")
		var gap := Vector2(window.size.x / 3.0, 2)
		check(not Geometry2D.is_point_in_polygon(gap, window.mouse_passthrough_polygon), "transparent header gap is excluded from the native input region")
	ui._show_help()
	await click(ui.refs.hide_dock)
	check(not ui.window_mode.concealed and ui.modal.visible, "eye button cannot hide the dock behind an active confirmation")
	await key(KEY_ESCAPE)
	await click(ui.refs.hide_dock)
	check(ui.window_mode.concealed and ui.refs.restore_dock.visible and not ui.refs.dock.visible and not ui.management_window.visible, "eye hides the scene and leaves a restore control")
	check(window.content_scale_size == Vector2i(40, 40), "hidden mode shrinks the actual native window to a 40-pixel eye")
	check(window.mouse_passthrough_polygon.is_empty(), "hidden recovery button has a complete native input area")
	var before: int = app.controller.model.state.gold
	app.controller.model.camp_clock = 0.0
	app._process(5.0)
	check(app.controller.model.state.gold == before + 1 and idle(), "hidden camp keeps producing without starting a battle")
	var preferences: Dictionary = ui.window_mode.export_dock_preferences()
	check(preferences.concealed and preferences.positions.camp == original_position, "hiding preserves the scene's position in preferences")
	await capture("ui-camp-hidden.png")
	await click(ui.refs.restore_dock)
	check(not ui.window_mode.concealed and ui.refs.dock.visible and window.size == original_size and window.position == original_position, "eye restores the full scene and its original geometry")
	ui.window_mode.restore_dock_preferences(preferences)
	ui._sync_dock_mode()
	await frame()
	check(ui.window_mode.concealed and window.content_scale_size == Vector2i(40, 40), "saved hidden mode restores with an accessible eye button")
	await click(ui.refs.restore_dock)
	check_layout("scene strip")
	await capture("ui-camp-strip.png")

func _test_exit_failure(button: Button) -> void:
	app.controller.saves.writable = false
	await click(button)
	check(ui.modal.visible and ui.refs.modal_title.text == "保存失败，仍要退出？", "quick exit preserves the game when its save fails")
	await key(KEY_ESCAPE)
	check(not ui.modal.visible and ui.is_inside_tree(), "cancelled exit leaves the current window available")
	ui._show_help()
	await click(button)
	check(ui.modal.visible and ui.refs.modal_title.text == "旅团操作指南", "quick exit cannot bypass an active modal")
	await key(KEY_ESCAPE)
	app.controller.saves.writable = true
	app.controller.save(false)

func _test_successful_exit(compact: bool) -> void:
	ui._set_compact(compact)
	app.controller.model.state.gold += 17
	app.controller.refresh()
	var expected_gold: int = app.controller.model.state.gold
	var save_path: String = app.controller.saves.path
	# Read back the isolated save during actual scene teardown, not a mocked quit.
	ui.tree_exiting.connect(func():
		var restored: Dictionary = app.SaveStore.new(save_path).read()
		check(restored.get("gold", -1) == expected_gold, "quick exit saves current progress before closing the actual game")
		print("QUICK_EXIT_COMPLETE mode=%s checks=%d failures=%d" % ["floating" if compact else "camp", checks, failures]))
	await click(ui.floating_status.quit_button if compact else ui.refs.quit, false)

func _test_uniform_camp_scale() -> void:
	var saved_preferences: Dictionary = ui.get_preferences()
	var saved_metrics: Callable = ui.window_mode.screen_metrics
	for dpi in [1.5, 2.0]:
		var usable := Rect2i(0, 0, 2560, 1400)
		ui.window_mode.screen_metrics = func(_screen): return {"usable": usable, "scale": dpi}
		ui.window_mode.dock_anchored = true
		ui.window_mode.set_scale(0.0)
		await frame()
		var baseline_size: Vector2i = ui.get_window().size
		var baseline_canvas: Vector2i = ui.get_window().content_scale_size
		var baseline_art: Array = ui.nav.roster.piece_rects()
		for index in range(1, ui.SCALE_OPTIONS.size()):
			var fraction: float = ui.SCALE_OPTIONS[index]
			ui.refs.ui_scale.select(index)
			ui.refs.ui_scale.item_selected.emit(index)
			await frame()
			var extent: Vector2i = ui.get_window().size
			check(absi(extent.x - roundi(baseline_size.x * fraction)) <= 1 and absi(extent.y - roundi(baseline_size.y * fraction)) <= 1, "camp width and height shrink together: %s / DPI %s" % [fraction, dpi])
			check(ui.get_window().content_scale_size == baseline_canvas and ui.nav.roster.piece_rects() == baseline_art, "camp scaling preserves its complete logical composition: %s / DPI %s" % [fraction, dpi])
			await click(ui.nav.roster)
			check(ui.management_window.visible and ui.active_page == "roster", "scaled entrance opens its management panel: %s / DPI %s" % [fraction, dpi])
			ui._return_to_camp()
		ui._set_compact(true)
		ui._set_compact(false)
		await frame()
		check(ui.get_window().size.x == roundi(baseline_size.x * 0.5) and ui.get_window().content_scale_size == baseline_canvas, "floating restore retains the camp scale and composition")
		ui._set_concealed(true)
		ui._set_concealed(false)
		await frame()
		check(ui.get_window().size.x == roundi(baseline_size.x * 0.5), "eye restore retains the reduced camp width")
		var config := ConfigFile.new()
		check(config.load(app.controller.preferences.path) == OK and config.get_value("display", "dock_scale", 0.0) == 0.5, "camp size is saved separately from the old DPI override")
	ui.window_mode.screen_metrics = saved_metrics
	ui.apply_preferences({"ui_scale": 2.0})
	check(ui.window_mode.ui_scale == 0.0, "old 200-percent DPI preference migrates to the default full-width camp")
	ui.apply_preferences(saved_preferences)
	ui._save_settings()
	await frame()

func _test_adaptive_windows(interaction := true) -> void:
	var profiles := [
		["1366-100", Vector2i(1366, 728), 1.0],
		["1366-125", Vector2i(1366, 728), 1.25],
		["1080p-150", Vector2i(1920, 1040), 1.5],
		["small-125", Vector2i(1024, 728), 1.25],
		["minimum", Vector2i(800, 560), 1.0],
		["2k-150", Vector2i(2560, 1400), 1.5],
		["ultrawide-100", Vector2i(3440, 1400), 1.0],
		["4k-200", Vector2i(3840, 2080), 2.0],
	]
	var actual := DisplayServer.screen_get_usable_rect(ui.get_window().current_screen)
	for profile in profiles:
		if profile[1].x > actual.size.x or profile[1].y > actual.size.y:
			print("SKIP graphical profile ", profile[0], ": larger than host display; pure layout checks still cover it")
			continue
		# Render the requested metrics without changing Windows display preferences.
		var usable := Rect2i(actual.position, profile[1])
		ui.window_mode.screen_metrics = func(_screen): return {"usable": usable, "scale": profile[2]}
		ui.window_mode.set_scale(0.0)
		if profile[0] == "minimum":
			ui.management_window.size = Vector2i(760, 300)
		await frame()
		check(usable.encloses(Rect2i(ui.get_window().position, ui.get_window().size)), "adaptive dock fits " + profile[0])
		check(ui.get_window().position.x == usable.position.x and ui.get_window().size.x == usable.size.x and ui.get_window().position.y + ui.get_window().size.y == usable.end.y, "camp fills the bottom edge at " + profile[0])
		var scenery_rect: Rect2 = ui.camp_dock.scenery.get_rect()
		check(scenery_rect.size.x == ui.camp_dock.size.x - ui.camp_dock.RAIL * 2 - 2 and scenery_rect.position.y >= ui.camp_dock.TOP and scenery_rect.end.y <= ui.camp_dock.size.y, "camp scenery fills the scene strip without covering navigation at " + profile[0])
		var groups_fit := true
		var entrances := [ui.nav.roster, ui.nav.forge, ui.nav.camp, ui.nav.pvp]
		for i in entrances.size():
			var entrance: Button = entrances[i]
			for rect in entrance.piece_rects():
				groups_fit = groups_fit and Rect2(Vector2.ZERO, entrance.size).encloses(rect)
			for j in range(i + 1, entrances.size()):
				groups_fit = groups_fit and not entrance.get_rect().intersects(entrances[j].get_rect())
		check(groups_fit, "building groups remain inside separate entrance hit areas at " + profile[0])
		check(ui.camp_dock.foreground_scenery.get_rect() == scenery_rect and ui.camp_dock.foreground_scenery.mouse_filter == Control.MOUSE_FILTER_IGNORE, "foreground decorations fit the strip and leave entrances clickable at " + profile[0])
		for page in ui.PAGE_NAMES:
			ui._navigate(page)
			await frame()
			check_layout(profile[0] + " " + page)
		ui._navigate("roster")
		ui.refs.roster_scroll.scroll_vertical = 0
		await capture("ui-adaptive-" + profile[0] + ".png")
		ui._return_to_camp()
		await capture("ui-dock-" + profile[0] + ".png")
		if interaction:
			await click(ui.nav.roster)
			check(ui.management_window.visible and ui.active_page == "roster", "dock facility opens panel at " + profile[0])
			var before: int = app.controller.model.member_by_id("knight").level
			app.controller.model.state.gold = 100000
			app.controller.model.state.camp = 20
			ui._select_hero("knight")
			await click(ui.refs.upgrade)
			check(app.controller.model.member_by_id("knight").level == before + 1, "scrolling reaches upgrade at " + profile[0])
		else:
			ui._navigate("roster")
		ui._show_help()
		await frame()
		check_layout(profile[0] + " dialog")
		if interaction:
			await click(ui.refs.modal_ok)
			check(not ui.modal.visible, "dialog confirmation reachable at " + profile[0])
		else:
			ui._close_modal()
		ui._set_compact(true)
		await frame()
		check(usable.encloses(Rect2i(ui.get_window().position, ui.get_window().size)), "floating geometry fits " + profile[0])
		check_layout(profile[0] + " floating")
		await capture("ui-floating-" + profile[0] + ".png")
		if interaction:
			await click(ui.floating_status.expand_button)
			check(not ui.window_mode.compact and ui.refs.dock.visible, "expand works at " + profile[0])
		else:
			ui._set_compact(false)
		ui._set_concealed(true)
		await frame()
		check(usable.encloses(Rect2i(ui.get_window().position, ui.get_window().size)) and ui.get_window().content_scale_size == Vector2i(40, 40), "hidden eye fits " + profile[0])
		ui._set_concealed(false)
	# Live metric change, not a reset: preserve logical UI sizing and recover position.
	ui.management_window.position = Vector2i(-5000, -5000)
	ui.window_mode.screen_metrics = func(_screen): return {"usable": Rect2i(actual.position, Vector2i(1366, 728)), "scale": 1.25}
	ui.window_mode.tick(0.6)
	await frame()
	check(Rect2i(actual.position, Vector2i(1366, 728)).encloses(Rect2i(ui.management_window.position, ui.management_window.size)), "display change recovers off-screen panel")
	# Old centered coordinates must not override the current monitor's bottom edge.
	var smaller := Rect2i(actual.position, Vector2i(1024, 728))
	var larger := Rect2i(actual.position, Vector2i(1920, 1040))
	ui.window_mode.screen_metrics = func(_screen): return {"usable": smaller, "scale": 1.0}
	ui.window_mode.restore_dock_preferences({"anchored": true, "positions": {"camp": actual.position + Vector2i(180, 300)}})
	ui._sync_dock_mode()
	await frame()
	var window := ui.get_window()
	check(window.size.x == smaller.size.x and window.position == Vector2i(smaller.position.x, smaller.end.y - window.size.y), "old centered preferences reopen a full-width bottom dock")
	ui._set_compact(true)
	ui.window_mode.screen_metrics = func(_screen): return {"usable": larger, "scale": 1.5}
	ui.window_mode.tick(0.6)
	ui._set_compact(false)
	await frame()
	check(window.size.x == larger.size.x and window.position == Vector2i(larger.position.x, larger.end.y - window.size.y), "expanding after a resolution and DPI change fills the new bottom edge")
	ui._set_concealed(true)
	ui.window_mode.screen_metrics = func(_screen): return {"usable": smaller, "scale": 1.25}
	ui.window_mode.tick(0.6)
	ui._set_concealed(false)
	await frame()
	check(window.size.x == smaller.size.x and window.position == Vector2i(smaller.position.x, smaller.end.y - window.size.y), "eye restore after a display change uses the new full-width dock")
	ui.window_mode.screen_metrics = Callable()
	ui._navigate("settings")
	ui.refs.ui_scale.select(2)
	ui.refs.ui_scale.item_selected.emit(2)
	await frame()
	var config := ConfigFile.new()
	check(config.load(app.controller.preferences.path) == OK and config.get_value("display", "dock_scale", 0.0) == 0.7, "camp scale selection persists separately from game progress")
	check(ui.window_mode.ui_scale == 0.7, "camp scale selection updates window sizing")
	ui.window_mode.set_scale(0.0)
	ui.refs.ui_scale.select(0)
	ui._save_settings()
	ui.window_mode.reset_layout()

func _test_pinned_input() -> void:
	ui._return_to_camp()
	ui.refs.pinned.button_pressed = false
	await click(ui.nav.settings)
	var window: Window = ui.management_window
	var original_rect := Rect2i(window.position, window.size)
	var motion: bool = ui.refs.motion.button_pressed
	var original_motion := motion
	await _check_native_panel_input("before pinning")
	for enabled in [true, false, true]:
		await click(ui.refs.pinned)
		check(ui.window_mode.pinned == enabled, "pin toggle updates the window controller: " + str(enabled))
		if DisplayServer.get_name() != "headless":
			check(window.always_on_top == enabled and ui.get_window().always_on_top, "pin toggle changes only management stacking: " + str(enabled))
		check(window.visible and not window.mouse_passthrough and Rect2i(window.position, window.size) == original_rect, "pin toggle preserves visible panel geometry and mouse input: " + str(enabled))
		check(window.gui_get_focus_owner() == ui.refs.pinned, "pin toggle preserves keyboard focus")
		await _check_native_panel_input("after pin toggle " + str(enabled))
		await click(ui.refs.motion)
		motion = not motion
		check(ui.refs.motion.button_pressed == motion, "another setting still responds after pin toggle")
		var native_id := window.get_window_id()
		ui.window_mode.set_pinned(window, enabled)
		check(window.get_window_id() == native_id, "reapplying the same pin setting does not recreate the window")
	ui._return_to_camp()
	ui.refs.pinned.button_pressed = false
	check(not window.visible, "changing a hidden panel's pin setting does not open it")
	ui.refs.pinned.button_pressed = true
	await click(ui.nav.settings)
	await _check_native_panel_input("after reopening a pinned panel")
	await click(ui.refs.close_window)
	check(not window.visible, "pinned panel remains closable")
	await click(ui.nav.settings)
	ui.refs.motion.button_pressed = original_motion

func _check_native_panel_input(context: String) -> void:
	if DisplayServer.get_name() != "Windows":
		return
	# Native hit testing catches a stale visible drawing that push_input cannot.
	var window: Window = ui.management_window
	if keyboard_input and not window.always_on_top:
		print("SKIP unpinned OS hit test in keyboard mode; other applications can cover this window")
		return
	window.grab_focus()
	await ui.get_tree().create_timer(0.2).timeout
	var scale := Vector2(window.size) / Vector2(window.content_scale_size)
	for control in [ui.refs.pinned, ui.refs.close_window]:
		var point := window.position + Vector2i(control.get_global_rect().get_center() * scale)
		check(DisplayServer.get_window_at_screen_position(point) == window.get_window_id(), "native mouse targets management " + context)

func check_layout(context: String) -> void:
	var good := true
	for button in ui.find_children("*", "BaseButton", true, false):
		if not button.is_visible_in_tree() or not button.get_window().visible:
			continue
		var viewport: Rect2 = button.get_viewport().get_visible_rect()
		var clipped := false
		var parent: Node = button.get_parent()
		while parent != null:
			if parent is ScrollContainer and not parent.get_global_rect().encloses(button.get_global_rect()):
				clipped = true
				var clip_rect: Rect2 = parent.get_global_rect()
				var button_rect: Rect2 = button.get_global_rect()
				if button_rect.position.x < clip_rect.position.x - 1 or button_rect.end.x > clip_rect.end.x + 1:
					good = false
					print("HORIZONTAL CLIP: ", context, " / ", button.text)
			parent = parent.get_parent()
		if not clipped and not viewport.grow(1).encloses(button.get_global_rect()):
			good = false
			print("OVERFLOW: ", context, " / ", button.text, " / ", button.get_global_rect())
	check(good, "visible buttons fit viewport: " + context)

func capture(filename: String) -> void:
	await frame()
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var result: Error = active_viewport().get_texture().get_image().save_png("res://artifacts/" + filename)
	check(result == OK, "screenshot " + filename)
