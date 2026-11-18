extends RefCounted
## Real scene/input checks using isolated saves. No player progress is loaded.
const Data = preload("res://scripts/models/game_data.gd")
var app: Control
var ui: Control
var checks := 0
var failures := 0
var keyboard_input := false
const ART := {"knight": "Humans/Knight/Bulwark", "ranger": "Humans/Ranger/Marksman", "cleric": "Humans/Knight/Paladin", "mage": "Humans/Warlock/Sorcerer", "rogue": "Humans/Assassin/Assassin", "warden": "Humans/Knight/Commander"}

# Test-only binding: production never assigns prototype rules to the art catalog.
class VisualModel extends "res://scripts/models/game_model.gd":
	func snapshot() -> Dictionary:
		var value := super.snapshot()
		var bindings := {"knight": "Humans/Knight/Bulwark", "ranger": "Humans/Ranger/Marksman", "cleric": "Humans/Knight/Paladin", "mage": "Humans/Warlock/Sorcerer", "rogue": "Humans/Assassin/Assassin", "warden": "Humans/Knight/Commander"}
		for hero in value.catalog:
			hero["visual_id"] = bindings[hero.id]
		return value

func _install_visual_fixture() -> void:
	var previous = app.controller
	var controller = app.GameController.new(VisualModel.new(), previous.saves, previous.preferences)
	controller.model.restore_state(previous.model.export_state())
	previous.dispose()
	app.controller = controller
	controller.attach_view(ui, false)
	controller.exit_requested.connect(func(): ui.get_tree().quit())
	controller.session_reset.connect(app.expedition_controller.reset_session)
	ui._select_hero("knight")

func _test_unbound_previews() -> void:
	var before: Dictionary = app.controller.model.export_state()
	await click(ui.nav.roster)
	_choose_roster_filter(0)
	var human_roles: Array = ui.refs.enemy_gallery.library.roles("Humans")
	var human_count := human_roles.size()
	check(ui.roster_cards.size() == human_count and ui.visual_members.size() == Data.HEROES.size(), "roster lists the same complete human catalog as the codex and binds only designed heroes")
	var complete := true
	for entry in human_roles:
		complete = complete and ui.roster_cards.has(str(entry.id))
	check(complete and ui.roster_cards.has("Humans/Samurai/Ronin"), "the complete human catalog, including Ronin, appears in the roster")
	ui._select_visual("Humans/Monk/IronFist")
	await frame()
	check(ui.refs.hero_portrait.visual_id == "Humans/Monk/IronFist" and ui.refs.portrait_action.item_count > 0 and ui.refs.upgrade.disabled and not ui.refs.gear_panel.visible, "new roster characters preview their real animations without inheriting stale gameplay")
	check(ui.refs.roster_browser.portrait_view.idle_only and _preview_preserves_proportions(ui.refs.hero_portrait), "residence keeps source proportions on the shared idle character ruler")
	ui.refs.search.text = "铁拳"
	ui.refs.search.text_changed.emit(ui.refs.search.text)
	check(ui.roster_cards["Humans/Monk/IronFist"].visible and ui.refs.roster_count.text == "1 人", "new characters participate in roster search")
	_choose_roster_filter(0)
	# 没接养成的卡：低饱和度 + 状态字 + 详情页不给任何数值，但仍然能看立绘。
	# 这里用接口选中而不是点卡：角色卡是滚动网格，鼠标模式下目标卡可能不在可视区，
	# 真实点击会落到相邻的卡上（键盘模式直接触发 pressed，所以两种模式表现不同）。
	var preview_id := "Humans/Warlock/Necromancer"
	ui._select_visual(preview_id)
	await frame()
	check(ui.roster_cards[preview_id].preview.modulate != Color.WHITE and ui.roster_cards[preview_id].status.text == "未实装", "unimplemented cards render desaturated with a 未实装 badge")
	check(ui.refs.upgrade.disabled and ui.refs.hero_skill.text == "—" and ui.refs.stat_values.hp.text == "—", "unbound portraits expose no invented gameplay or recruitment")
	var actor: AnimatedSprite2D = ui.refs.hero_portrait.actor
	var first_frame := actor.frame
	var first_progress := actor.frame_progress
	await ui.get_tree().create_timer(0.18).timeout
	check(actor.is_playing() and (actor.frame != first_frame or actor.frame_progress != first_progress), "residence portrait cycles idle frames")
	var browser = ui.refs.roster_browser
	var codex = ui.refs.enemy_gallery
	check(browser.index_view.get_script() == codex.index_view.get_script() and browser.portrait_view.get_script() == codex.portrait_view.get_script() and browser.journal_view.get_script() == codex.journal_view.get_script(), "roster and codex use the same index, portrait and journal components")
	browser.portrait_view.playback.pressed.emit()
	app.controller.refresh()
	check(browser.paused and not actor.is_playing(), "roster data refresh preserves the shared player's paused state")
	browser.portrait_view.playback.pressed.emit()
	check(actor.is_playing(), "shared player resumes the roster portrait")
	browser.speed.select(2)
	browser.speed.item_selected.emit(2)
	check(actor.speed_scale == 2.0, "shared player applies roster preview speed")
	browser.next_entry.pressed.emit()
	check(ui.selected_visual != preview_id and browser.current_selection == ui.selected_visual, "shared next-page navigation selects a roster entry through the controller")
	ui._select_visual(preview_id)
	browser.speed.select(1)
	browser.speed.item_selected.emit(1)
	await frame()
	await capture("ui-roster-preview.png")
	# 点击链路单独验一次（用首行可见的已招募成员），保证卡是真的能点。
	await click(ui.roster_cards[ART.knight])
	check(ui.selected_visual == ART.knight and ui.roster_cards[ART.knight].preview.modulate == Color.WHITE and ui.roster_cards[ART.knight].status.text.begins_with("Lv."), "clicking a card selects it, keeps full saturation and shows the level badge")
	ui.refs.roster_browser.journal_scroll.scroll_vertical = 0
	await capture("ui-roster-integrated.png")
	check(ui.refs.roster_browser.lineup.members.size() == 2, "deployed lineup shows two current members without a duplicate page")
	await click(ui.refs.roster_browser.lineup.slots.get_child(0))
	check(ui.roster_filter == 1 and app.controller.model.state.party.has(str(ui.visual_members[ui.selected_visual])), "lineup shortcut selects an owned deployed character")
	_choose_roster_filter(1)
	check(ui.roster_filter == 1 and ui.refs.roster_count.text == "3 人", "owned filter narrows the single roster list")
	_choose_roster_filter(0)
	check(ui.refs.roster_count.text == "%d 人" % human_count, "all-members state lists the complete catalog")
	ui._select_visual(preview_id)
	await frame()
	check(ui.refs.hero_portrait.visual_id == preview_id and ui.refs.upgrade.disabled, "selecting another preview does not enable prototype recruitment")
	await click(ui.refs.upgrade)
	await capture("ui-recruit-preview.png")
	var original_size: Vector2i = ui.management_window.size
	ui.management_window.size = ui.management_window.min_size
	await frame()
	ui._select_visual(preview_id)
	await frame()
	check_layout("minimum residence with animated cards")
	check(ui.refs.hero_portrait.actor.scale.x > 0, "small-window portrait retains a visible pixel scale")
	await capture("ui-roster-preview-small.png")
	ui.management_window.size = original_size
	await frame()
	_choose_roster_filter(0)
	await _test_unbound_equipment()
	await _test_forge_selection_after_filter()
	await click(ui.nav.expedition)
	await click(ui.expedition.codex_button)
	await frame()
	var gallery = ui.refs.enemy_gallery
	check(gallery.cards.size() == gallery.library.roles("Humans").size() + gallery.library.roles("Monsters").size() and gallery.library.roles("Familiars").is_empty(), "codex contains only active humans and monsters")
	for id in gallery.cards:
		if not gallery.cards[id].visible:
			continue
		await click(gallery.cards[id])
		check(gallery.preview.visual_id == id and gallery.action_picker.item_count == gallery.library.entries[id].animations.size() + _effect_action_count(gallery, id), "enemy selection exposes its own actions: " + str(id))
	var undead_index := 0
	for index in gallery.filter.item_count:
		if gallery.filter.get_item_metadata(index) == "Undead":
			undead_index = index
	gallery.filter.select(undead_index)
	gallery.filter.item_selected.emit(undead_index)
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
	check(drawn_size.x <= gallery.preview.size.x - 8 and drawn_size.y <= gallery.preview.size.y - 8, "codex art uses the available portrait area without clipping")
	check(gallery.traits.text == gallery.almanac[gallery.selected].summary and gallery.attribute_rows.get_child_count() == 8, "almanac shows authored descriptions and qualitative roles without invented combat stats")
	gallery.set_enemy_details({"Monsters/Void/Colossus": {"traits": "Interface test", "attributes": {"Test attribute": "pending"}}})
	check(gallery.traits.text == "Interface test" and gallery.attribute_rows.get_child_count() == 2 and gallery.attribute_rows.get_child(1).text == "pending", "enemy details accept supplied descriptions and attribute rows")
	await click(gallery.cards["Monsters/Swamp/Bomber"])
	check(gallery.traits.text == gallery.almanac[gallery.selected].summary and gallery.attribute_rows.get_child_count() == 8, "selecting another character restores its own almanac description")
	gallery.set_enemy_details({})
	await click(gallery.cards["Monsters/Void/Colossus"])
	await click(gallery.signature_play)
	check(gallery.preview.action != "idle" and gallery.preview.action == gallery.action_picker.get_selected_metadata(), "signature demonstration plays a real character animation")
	await click(gallery.previous_entry)
	check(gallery.selected != "Monsters/Void/Colossus", "previous entry turns the almanac page")
	await click(gallery.next_entry)
	check(gallery.selected == "Monsters/Void/Colossus", "next entry returns to the selected page")
	check(ui.refs.management.theme != null, "almanac applies warm-paper chrome to the native management window")
	await capture("ui-enemy-gallery.png")
	ui.management_window.size = ui.management_window.min_size
	await frame()
	await click(gallery.cards["Monsters/Void/VoidMage"])
	check(gallery.selected == "Monsters/Void/VoidMage", "small gallery scroll reaches the last enemy")
	check_layout("minimum enemy gallery")
	check(ui.management_window.get_visible_rect().encloses(gallery.preview.get_global_rect()) and ui.management_window.get_visible_rect().encloses(gallery.replay.get_global_rect()), "small gallery keeps the portrait and playback controls on screen")
	check(ui.management_window.get_visible_rect().encloses(gallery.journal_scroll.get_global_rect()), "small almanac keeps its scrolling journal on screen")
	gallery.journal_scroll.ensure_control_visible(gallery.story)
	await frame()
	check(gallery.journal_scroll.get_global_rect().has_point(gallery.story.get_global_rect().get_center()), "small almanac can scroll to the travel note")
	await capture("ui-enemy-gallery-small.png")
	ui.management_window.size = original_size
	await frame()
	await click(ui.refs.codex_back)
	await frame()
	check(not gallery.preview.actor.is_playing(), "returning to the map hides the codex and pauses animations")
	check(ui.refs.management.theme == preload("res://assets/ui/game_theme.tres"), "leaving the almanac preserves the shared samurai theme")
	ui._return_to_camp()
	check(not ui.refs.hero_portrait.actor.is_playing(), "closed residence pauses its portrait")
	check(app.controller.model.export_state() == before and idle(), "viewing people and enemy animations cannot modify gameplay or start combat")

## 招募面、结算面、地图标记的守门断言。
##
## 这一组以前**完全没有**：冒烟只数了"出阵 2 人"，没人验"这两人的按钮点不点得动"，
## 于是"出阵 2/2 但只有一个人能点 / 大厅三张卡全是未解锁"这种逻辑错误
## 一路活到玩家手里。这里补三个纯视图断言（不改存档、不真打一场）。
func _test_recruit_surface() -> void:
	# 1) 出阵条：成员个数和"真正可点的个数"是两件事。
	var lineup = ui.refs.roster_browser.lineup
	var slots: Array = lineup.slots.get_children()
	var clickable := 0
	for slot in slots:
		if not slot.disabled and not str(slot.member_id).is_empty():
			clickable += 1
	check(clickable == lineup.members.size(),
		"every deployed member has a clickable deployment card (%d of %d)" % [clickable, lineup.members.size()])

	# 2) 大厅：候选职业应已解锁；金币和容量是否允许招募，以模型为准。
	var cards: Array = ui.lobby_rows.get_children()
	var blocked := 0
	var availability_matches := true
	for index in cards.size():
		var card = cards[index]
		# Portrait inspection and recruitment are separate actions on the same row.
		var action: Button = card.get_node_or_null("Recruit")
		if action == null:
			availability_matches = false
			continue
		if String(action.text).contains("未解锁"):
			blocked += 1
		var id: String = ui.presentation.lobby[index].id
		var offer: Dictionary = ui.presentation.members[id].actions.recruit
		availability_matches = availability_matches and action.disabled == (not bool(offer.ok))
	check(availability_matches, "lobby recruit buttons follow actual funds and capacity availability")
	check(cards.size() == ui.presentation.get("lobby", []).size(),
		"the lobby lists exactly the candidates the model offers")
	check(blocked == 0, "no lobby candidate is offered as locked")
	check(cards.size() > 0, "the lobby still has candidates to recruit")

	# 3) 结算面板：三个出口，且「下一关」只在胜利时出现。
	var layer = ui.expedition.battle_layer
	layer.set_snapshot({"settlement": {"won": true, "stage": "风语林地 · 第 1 关", "waves": 3,
		"wave": 3, "seconds": 20, "gold": 8, "wood": 4, "metals": 0, "first_clear": true,
		"auto": false, "rate": 0.55, "has_next": true, "next_label": "苔径",
		"cleared_before": false, "delay": 4.0}})
	await frame()
	check(layer.settle_panel.visible and layer.settle_map_button.visible
		and layer.settle_retry_button.visible and layer.settle_next_button.visible,
		"a victory settlement offers map / retry / next")
	check(not layer.settle_map_button.disabled and not layer.settle_retry_button.disabled
		and not layer.settle_next_button.disabled,
		"settlement buttons are real buttons, not placeholders")
	check(layer.settle_retry_button.text == "重玩", "a first clear offers a plain retry")
	layer.set_snapshot({"settlement": {"won": false, "stage": "风语林地 · 第 1 关", "waves": 3,
		"wave": 2, "seconds": 9, "gold": 0, "wood": 0, "metals": 0, "first_clear": false,
		"auto": false, "rate": 1.0, "has_next": false, "next_label": "",
		"cleared_before": false, "delay": 4.0}})
	await frame()
	check(not layer.settle_next_button.visible and layer.settle_map_button.visible,
		"a loss hides the next-stage button and keeps the way back")
	layer.set_snapshot({"settlement": {"won": true, "stage": "风语林地 · 第 2 关", "waves": 3,
		"wave": 3, "seconds": 18, "gold": 5, "wood": 2, "metals": 0, "first_clear": false,
		"auto": false, "rate": 0.55, "has_next": false, "next_label": "",
		"cleared_before": true, "delay": 4.0}})
	await frame()
	check(layer.settle_retry_button.text == "重玩 · 刷关",
		"replaying a cleared stage is labelled as farming")
	layer.clear()

	# 4) 地图钉子：已通关打勾、当前关高亮、没解锁的灰掉。
	var map_view = ui.expedition.map_view
	map_view.set_map(null, [
		{"id": "a", "label": "第一关", "position": Vector2(0.2, 0.4), "available": true, "cleared": true, "reason": ""},
		{"id": "b", "label": "第二关", "position": Vector2(0.5, 0.4), "available": true, "cleared": false, "reason": ""},
		{"id": "c", "label": "第三关", "position": Vector2(0.8, 0.4), "available": false, "cleared": false, "reason": "先通关第二关"},
	], "b")
	await frame()
	check(String(map_view.markers[0].text).begins_with("✓"),
		"a cleared stage is marked on the map")
	check(String(map_view.markers[1].text).begins_with("▶"),
		"the stage the player is pointing at is highlighted")
	check(map_view.markers[2].disabled and map_view.markers[2].call("seal_color") != map_view.markers[1].call("seal_color"),
		"a stage that is still locked is greyed out and disabled")
	map_view.set_map(null, [], "")

	# 5) 居所的天赋块**只读**。天赋在招募那一刻就定了，这里曾经挂着一个
	#    永远灰着的「刷新天赋」按钮 —— 一个按不动却摆在那里的按钮，
	#    玩家只会理解成"功能坏了"。
	var talent_block = ui.talent_block
	var talent_buttons: Array = talent_block.find_children("*", "Button", true, false) if talent_block != null else []
	check(talent_block != null and talent_buttons.is_empty(),
		"the talent block is read-only: no reroll button survives in the roster")

	# 6) 首领要**看起来**是首领。它和杂兵是同一个战斗职业（tank），
	#    造型、体型、血条三条里至少不能全一样 —— 否则玩家会拿打杂兵的经验
	#    去接一个 11 倍血的怪。这里量的是真实渲染结果，不是常量表。
	var field = ui.expedition.battle_layer.battle_view
	field.set_snapshot({"map": {"width": 10, "height": 8,
			"deployment": ["1110000222", "1110000222", "1110000222", "1110000222",
				"1110000222", "1110000222", "1110000222", "1110000222"]},
		"units": [
			{"id": "e00", "team": "blue", "class_id": "tank", "position": Vector2(8.5, 3.5),
				"hp": 500.0, "max_hp": 500.0, "visual": "Monsters/Swamp/FungalGiant",
				"boss": true, "phase": "idle", "body_size": Vector2(0.6, 0.6)},
			{"id": "e01", "team": "blue", "class_id": "mage", "position": Vector2(9.5, 1.5),
				"hp": 100.0, "max_hp": 100.0, "visual": "Monsters/Void/VoidMage",
				"boss": false, "phase": "idle", "body_size": Vector2(0.6, 0.6)}],
		"projectiles": [], "hits": [], "hit_life": 0.26, "swings": {}, "wave_seconds": 45.0})
	await frame()
	var boss_height: float = field.unit_height("e00")
	var mob_height: float = field.unit_height("e01")
	check(boss_height > mob_height * 1.15,
		"the duel leader renders visibly taller than a regular enemy (%.0f vs %.0f px)" % [boss_height, mob_height])
	var cell: Vector2 = field._cell_size()
	var boss_unit: Dictionary = field.snapshot.units[0]
	var mob_unit: Dictionary = field.snapshot.units[1]
	var boss_bar: Rect2 = field._place_bar(boss_unit, cell, [])
	var mob_bar: Rect2 = field._place_bar(mob_unit, cell, [])
	check(boss_bar.size.x > mob_bar.size.x and boss_bar.size.y > mob_bar.size.y,
		"the leader's health bar is wider and taller than a mob's")
	field.clear()


func _first_button(node: Node) -> Control:
	if node is Button:
		return node
	for child in node.get_children():
		var hit := _first_button(child)
		if hit != null:
			return hit
	return null


func _test_window_usability() -> void:
	ui._navigate("expedition")
	ui._show_codex(true)
	ui.management_window.size = ui.management_window.min_size
	await frame()
	var gallery = ui.refs.enemy_gallery
	var viewport: Rect2 = ui.management_window.get_visible_rect()
	var accessible := true
	for control in [gallery.playback, gallery.previous_entry, gallery.next_entry, gallery.replay, ui.refs.codex_back]:
		accessible = accessible and control.is_visible_in_tree() and viewport.encloses(control.get_global_rect())
		accessible = accessible and control.size.x >= 32 and control.size.y >= 32
	check(accessible, "minimum codex keeps playback, paging and back controls visible with usable hit areas")
	check(viewport.encloses(ui.refs.management.get_global_rect()), "minimum codex does not stretch the window horizontally")
	check(_preview_preserves_proportions(gallery.preview), "minimum codex preserves smaller enemies alongside large catalog creatures")
	await click(gallery.playback)
	check(gallery.paused and not gallery.preview.actor.is_playing(), "minimum codex can pause its animation")
	await click(gallery.playback)
	var selected: String = gallery.selected
	await click(gallery.next_entry)
	check(gallery.selected != selected, "minimum codex can page without enlarging the window")
	gallery.search.grab_focus()
	ui.show_modal("操作说明", "检查关闭后返回原输入框。")
	await frame()
	check(gallery.search.focus_mode == Control.FOCUS_NONE, "dialog also blocks the codex search field from keyboard focus")
	await key(KEY_ESCAPE)
	check(ui.management_window.gui_get_focus_owner() == gallery.search, "closing a dialog restores the original search focus")
	await key(KEY_ESCAPE)
	check(ui.management_window.visible and not ui.refs.codex_page.visible and ui.expedition.codex_button.has_focus(), "Escape returns from codex to map and restores its entry focus")
	ui.management_window.size = ui.management_window.min_size
	await frame()
	check(ui.management_window.get_visible_rect().encloses(ui.refs.management.get_global_rect()), "unavailable expedition fits minimum height without stretching the panel")
	check_layout("minimum unavailable expedition")
	await key(KEY_ESCAPE)
	check(not ui.management_window.visible, "a second Escape closes the map")
	ui.window_mode.reset_layout()
	await frame()

func _drop_selected_into_lineup() -> void:
	var card = ui.roster_cards[ui.selected_visual]
	var data := {"kind":"roster_member", "id":card.member_id, "visual":ui.selected_visual, "source":"roster"}
	ui.refs.roster_browser.lineup._drop_data(Vector2.ZERO, data)
	await frame()

func _preview_preserves_proportions(preview: Control) -> bool:
	var drawn: Vector2 = preview.visible_bounds.size * preview.actor.scale
	var room := preview.size - Vector2(8, 8)
	return preview.preserve_relative_size and drawn.x > 0 and drawn.y > 0 and drawn.x <= room.x and drawn.y <= room.y

func _choose_roster_filter(index: int) -> void:
	if ui.refs.filter.selected != index:
		ui.refs.filter.pressed.emit()
	else:
		ui.refs.search.text = ""
		ui.refs.search.text_changed.emit("")

func _test_unbound_equipment() -> void:
	var before: Dictionary = app.controller.model.export_state()
	var selected: String = ui.selected_visual
	check(not ui.pages.has("forge") and not ui.refs.has("forge_grid") and not ui.refs.has("forge_portrait"), "equipment shares the roster's single list and animation player")
	check(not ui.refs.gear_panel.visible and ui.refs.forge.disabled, "unimplemented artwork exposes no equipment upgrade")
	ui._forge_selected()
	check(app.controller.model.export_state() == before, "unimplemented equipment never spends on a stale member")
	await click(ui.nav.forge)
	check(ui.nav.forge.disabled and ui.selected_visual == selected and not ui.refs.gear_panel.visible, "reserved smith entrance cannot change the residence selection")
	await click(ui.nav.roster)
	ui._select_hero("knight")
	await frame()
	ui.refs.roster_browser.journal_tabs.current_tab=2
	await frame()
	check(ui.refs.roster_browser.journal_view.actions.get_global_rect().encloses(ui.refs.forge.get_global_rect()), "residence equipment action stays in the fixed footer")
	check(ui.refs.hero_portrait.visual_id == ui.selected_visual and ui.refs.gear_title.text.begins_with("兵装"), "integrated equipment describes the selected character")
	var data: Dictionary = ui.presentation.members[ui.visual_members[ui.selected_visual]]
	check(ui.refs.forge_preview.text.contains(str(data.material_name)) and ui.refs.forge_preview.text.contains("金币"), "equipment shows the character's actual material and gold costs")
	await capture("ui-integrated-equipment.png")
	var original_size: Vector2i = ui.management_window.size
	ui.management_window.size = ui.management_window.min_size
	await frame()
	await frame()
	check(ui.management_window.get_visible_rect().encloses(ui.refs.forge.get_global_rect()), "small roster keeps its integrated forge action on screen")
	check_layout("minimum integrated equipment")
	await capture("ui-integrated-equipment-small.png")
	ui.management_window.size = original_size
	_choose_roster_filter(0)
	ui._select_visual(selected)
	await frame()
	check(not ui.refs.gear_panel.visible and ui.refs.forge.disabled, "switching back to unimplemented artwork hides stale equipment offers")
	check(app.controller.model.export_state() == before, "equipment navigation never mutates gameplay")

## A numeric refresh must preserve a deliberately selected character, even if
## the current owned-only filter hides their card.
func _test_forge_selection_after_filter() -> void:
	_choose_roster_filter(1)
	check(ui.roster_filter == 1 and not ui.roster_cards[ART.mage].visible and ui.roster_cards[ART.knight].visible, "owned filter hides unrecruited members and keeps owned members")
	# 意图不变：筛选把某张卡藏起来的情况下选中它，后续刷新不能把选中项打回首张。
	ui._select_visual(ART.mage)
	await frame()
	check(ui.selected_visual == ART.mage, "a selection the filter hides is not reset by the next refresh")
	_choose_roster_filter(0)
	check(ui.roster_filter == 0 and ui.selected_visual == ART.mage and ui.roster_cards[ART.mage].visible, "clearing the filter restores the card without stealing the selection")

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
	if ui.pages.settings.is_ancestor_of(button):
		ui.pages.settings.reveal_control(button)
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
	await _test_achievement_book()
	if OS.get_cmdline_user_args().has("--achievements-only"):
		print("ACHIEVEMENTS_SMOKE_COMPLETE checks=%d failures=%d" % [checks, failures])
		ui.get_tree().quit(failures)
		return
	await _test_unbound_previews()
	await _test_recruit_surface()
	await _test_window_usability()
	if OS.get_cmdline_user_args().has("--portraits-only"):
		print("PORTRAITS_SMOKE_COMPLETE input=%s checks=%d failures=%d" % ["keyboard" if keyboard_input else "native_mouse", checks, failures])
		ui.get_tree().quit(failures)
		return
	_install_visual_fixture()
	check(idle(), "startup shows preparation without constructing a battle")
	check(not ui.management_window.visible and ui.refs.dock.visible, "startup shows only the dock native window")
	check(ui.get_window().content_scale_size == Vector2i(1280, 160) and ui.get_window().content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP, "dock locks its authored 8:1 canvas and preserves aspect ratio")
	if DisplayServer.get_name() != "headless":
		check(ui.get_window().borderless, "native dock has no OS border")
	else:
		print("SKIP native border and stacking assertions: headless display has no OS window flags")
	check(not ui.get_window().gui_embed_subwindows, "native subwindows are enabled")
	check(ui.camp_dock.scenery.visible and ui.camp_dock.scenery.get_node("CloudFuji01").texture is AnimatedTexture and ui.camp_dock.scenery.has_node("CherryTree01"), "normal game startup displays the supplied scenery assets")
	check(ui.camp_dock.scenery.mouse_filter == Control.MOUSE_FILTER_IGNORE and ui.camp_dock.scenery.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "camp scenery remains crisp and cannot intercept facility clicks")
	var facility_art_ready := true
	for facility in [ui.nav.roster, ui.nav.forge, ui.nav.camp, ui.nav.achievements, ui.nav.pvp]:
		facility_art_ready = facility_art_ready and facility.art_nodes().size() >= 2
		for art in facility.art_nodes():
			if art==ui.camp_dock.get_node("Camp/ThatchHouse"):
				facility_art_ready = facility_art_ready and art.texture.resource_path=="res://assets/backgrounds/frames/camp_levels/level_%02d.png"%mini(app.controller.model.state.camp,39)
			else:
				facility_art_ready = facility_art_ready and art.texture is AnimatedTexture and art.texture.get_frame_texture(0).resource_path.begins_with("res://assets/backgrounds/frames/")
	check(facility_art_ready, "camp entrances resolve their artwork and headquarters reflects the current camp level")
	var inn: TextureRect = ui.nav.roster.art_nodes()[1]
	var original_offset := Vector2(inn.offset_left, inn.offset_top)
	inn.position += Vector2(3, -2)
	app.controller.refresh()
	ui.camp_dock.arrange()
	check(Vector2(inn.offset_left, inn.offset_top).is_equal_approx(original_offset + Vector2(3, -2)), "data refresh and layout never reset an individually edited building")
	inn.position -= Vector2(3, -2)
	ui.camp_dock.set_background(ui.camp_dock.scenery.get_node("CloudFuji01").texture)
	check(not ui.camp_dock.scenery.visible and not ui.camp_dock.foreground_scenery.visible, "a supplied replacement background takes precedence over default scenery")
	ui.camp_dock.set_background(null)
	check(ui.camp_dock.scenery.visible and ui.camp_dock.foreground_scenery.visible, "clearing a replacement restores the default camp scenery")
	await _test_uniform_camp_scale()
	var dock_size := ui.get_window().size
	var dock_position := ui.get_window().position
	await capture("ui-home.png")
	check(ui.expedition.stage_summary.text == "尚未选择关卡" and ui.expedition.team_summary.text.begins_with("出战"), "startup shows no stage yet but already reports the real party")
	# 远征入口已接回战斗内核：provider 绑上之后关卡/队伍可选，只有"没选关"时不能出发。
	check(not ui.expedition.stage_button.disabled and not ui.expedition.team_button.disabled and ui.expedition.start_button.disabled, "PvE controls wake up with the module bound, but start still waits for a stage")
	app._process(20.0)
	check(idle() and app.controller.model.state.wins == 0 and app.controller.model.combat_clock == 0, "waiting in the shell never advances or rewards combat")
	app.controller.model.state = Data.starting_state()
	app.controller.model.camp_clock = 0.0
	# 容量夹具：营火 Lv.8 才够把"招募 / 编队 / 营火扩建"三段都跑到边界
	# （派遣 4 / 招募 5 / 职业 5），否则下面的用例会撞在开局上限上而不是被测的行为上。
	app.controller.model.state.camp = 8
	app.controller.model.state.materials.iron = 400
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
	await click(ui.refs.roster_browser.lineup.slots.get_child(0))
	check(ui.roster_filter == 1 and not ui.roster_cards[ART.mage].visible, "deployed shortcut narrows the roster to owned members")
	_choose_roster_filter(0)
	check(ui.roster_filter == 0 and ui.roster_cards[ART.mage].visible, "all-members toggle reveals available members")
	_choose_roster_filter(0)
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
	await click(ui.roster_cards[ART.knight])
	# 价格整体乘了 PRICE_SCALE（见 Data），开局那点金币不够升一级。
	# 这条断言验的是"扣掉的钱等于按钮上写的价"，不是"开局付不付得起"，所以先补足余额。
	app.controller.model.state.gold = Data.level_cost(app.controller.model.member_by_id("knight")) + 500
	app.controller.refresh()
	var gold_before_upgrade: int = app.controller.model.state.gold
	var level_cost: int = Data.level_cost(app.controller.model.member_by_id("knight"))
	await click(ui.refs.upgrade)
	check(app.controller.model.member_by_id("knight").level == 2 and app.controller.model.state.gold == gold_before_upgrade - level_cost, "upgrade button charges shown cost once")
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
	check(ui.refs.selection_empty.visible and not ui.refs.roster_empty.visible and not ui.roster_cards[ART.knight].visible, "search renders an empty state")
	ui.refs.search.text = "法师"
	ui.refs.search.text_changed.emit(ui.refs.search.text)
	check(ui.roster_cards[ART.mage].visible and not ui.roster_cards[ART.knight].visible, "search filters by job")
	ui.refs.search.text = ""
	ui.refs.search.text_changed.emit("")
	ui.refs.filter.select(0)
	ui.refs.filter.item_selected.emit(0)
	check(ui.roster_cards[ART.mage].visible and ui.roster_cards[ART.knight].visible, "all-members state includes both owned and unowned members")
	ui.refs.filter.select(0)
	ui.refs.filter.item_selected.emit(0)
	# 职业锁是设计门槛（法师要牧师 Lv.8、刺客要守卫 Lv.5），这里把前置等级推到位，
	# 才测得到"招募 / 编队"本身，而不是又测一遍锁。
	app.controller.model.member_by_id("cleric").level = 8
	app.controller.model.member_by_id("knight").level = 5
	# 夹具的钱要把"招募 2 人 + 强化 1 次 + 营火从 8 级扩建"一起覆盖掉。
	# 营火那笔按当前曲线现算，改经济数值时这里不用跟着改。
	app.controller.model.state.gold = 4000 + Data.camp_upgrade_gold(8)
	app.controller.model.state.wood = 400 + Data.camp_upgrade_wood(8)
	app.controller.refresh()
	await click(ui.roster_cards[ART.mage])
	await click(ui.refs.upgrade)
	check(not app.controller.model.member_by_id("mage").is_empty(), "recruit action updates selected detail")
	await _drop_selected_into_lineup()
	check(not ui.modal.visible and app.controller.model.state.party.has("mage") and app.controller.model.state.party.size() == 3, "drag deployment takes effect immediately without a modal")
	check(idle(), "immediate deployment does not initialize battle")
	await click(ui.roster_cards[ART.rogue])
	await click(ui.refs.upgrade)
	await _drop_selected_into_lineup()
	check(not ui.modal.visible and app.controller.model.state.party.size() == 4, "party grows to the camp cap of four")
	check(idle(), "a fourth deployment still does not start a battle")
	await click(ui.roster_cards[ART.cleric])
	check(not ui.refs.roster_browser.lineup.can_deploy({"kind":"roster_member", "id":ui.selected_hero, "source":"roster"}) and ui.refs.roster_browser.lineup.summary.tooltip_text.contains("最多派出"), "full team prevents another deployment and explains capacity at the lineup")
	await click(ui.nav.roster)
	await click(ui.roster_cards[ART.ranger])
	var wood: int = app.controller.model.state.wood
	var gold_before_forge: int = app.controller.model.state.gold
	ui.refs.roster_browser.journal_tabs.current_tab=2
	await frame()
	await click(ui.refs.forge)
	check(app.controller.model.member_by_id("ranger").gear == 1 and app.controller.model.state.wood == wood - Data.forge_cost({"id": "ranger", "gear": 0}) and app.controller.model.state.gold == gold_before_forge - Data.forge_gold_cost({"id": "ranger", "gear": 0}), "forge charges material and gold once")
	await click(ui.nav.camp)
	await click(ui.refs.camp_upgrade)
	check(app.controller.model.state.camp == 9, "camp button expands camp")
	ui.show_offline()
	var gold: int = app.controller.model.state.gold
	ui._close_modal()
	ui.show_offline()
	ui._close_modal()
	check(app.controller.model.state.gold == gold, "opening offline record never awards twice")
	await click(ui.nav.expedition)
	await key(KEY_SPACE)
	check(idle(), "space cannot bypass expedition preparation")
	# Isolate mock signals from the live provider so it cannot replace the test map.
	var previous_provider = app.expedition_controller.provider
	app.expedition_controller.unbind_provider()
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
	# 「选择队伍」不是空按钮：它除了问模块要编队信息，还真的把玩家切到旅团整备
	# （远征沿用的就是那份出阵名单）。以前这里只 emit 一句话、页面原地不动。
	check(requests == ["stage", "team"] and ui.active_page == "roster" and idle(),
		"selection buttons dispatch requests, and the team button really opens the roster")
	await click(ui.nav.expedition)
	check(ui.active_page == "expedition", "the expedition page is still where the player left it")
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
	var departure_deadline:=Time.get_ticks_msec()+5000
	while not requests.has("start") and Time.get_ticks_msec()<departure_deadline:await frame()
	check(requests == ["stage", "team", "start"] and idle(), "explicit start emits once and does not run the legacy battle")
	ui.expedition.stage_selection_requested.disconnect(stage_handler)
	ui.expedition.team_selection_requested.disconnect(team_handler)
	ui.expedition.start_requested.disconnect(start_handler)
	ui.expedition.set_provider_available(false)
	app.expedition_controller.bind_provider(previous_provider)
	ui._show_help()
	await click(ui.nav.camp)
	check(ui.active_page == "expedition" and ui.modal.visible, "dialog blocks clicks on underlying navigation")
	await key(KEY_TAB)
	check(ui.modal.is_ancestor_of(ui.dialog_window.gui_get_focus_owner()), "tab focus remains inside confirmation viewport")
	await key(KEY_2)
	check(ui.active_page == "expedition", "page shortcut is blocked while dialog is open")
	await key(KEY_ESCAPE)
	await click(ui.nav.pvp)
	# 竞技场曾经摆着「创建房间」「加入房间」两个永远 disabled 的按钮和一个没人读的
	# 房间码输入框 —— 点了什么都不会发生，比没有按钮更糟。这里钉住"页面里不许再有
	# 按不动的控件"，而不是像以前那样断言那两个假按钮"仍然是禁用的"。
	var dead: Array[String] = []
	for node in ui.pages.pvp.find_children("*", "BaseButton", true, false):
		if (node as BaseButton).disabled:
			dead.append(str(node.name))
	check(dead.is_empty(), "pvp page keeps no dead buttons: %s" % [dead])
	check(not ui.refs.has("create_room") and not ui.refs.has("join_room") and not ui.refs.has("room_address"),
		"placeholder room controls are gone instead of being left switched off")
	await click(ui.nav.settings)
	await click(ui.refs.motion)
	check(ui.refs.motion.button_pressed and not ui.refs.hero_portrait.motion_enabled, "reduce motion reaches character previews")
	await click(ui.nav.roster)
	check(not ui.refs.hero_portrait.actor.is_playing(), "reduced-motion portrait remains paused when opened")
	await click(ui.nav.forge)
	check(ui.active_page == "roster" and not ui.refs.hero_portrait.actor.is_playing() and not ui.roster_cards[ui.selected_visual].preview.actor.is_playing(), "reserved smith entrance leaves residence and reduced-motion previews unchanged")
	await click(ui.nav.settings)
	await click(ui.refs.motion)
	await click(ui.nav.roster)
	check(ui.refs.hero_portrait.actor.is_playing(), "portrait resumes when reduce motion is disabled")
	await click(ui.nav.settings)
	# 经济测试的入口在"开发测试"面板里：只确认它挂上了、文案是关闭态。
	# **不点它**——打开会把资源补到 10 亿，后面所有跟金币有关的断言都会失真。
	check(ui.economy_button != null and ui.economy_button.text.contains("经济测试")
		and ui.economy_summary != null, "the economy test switch is mounted in the dev panel")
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
	# 恢复闭环：刚写的备份要能被找回来，且恢复后进度回到备份那一刻。
	var backup_at: String = app.controller.saves.latest_reset_backup()
	check(not backup_at.is_empty() and ui.restore_available, "reset backup is discoverable and enables the restore control")
	ui._confirm_restore()
	await click(ui.refs.modal_ok)
	check(app.controller.model.state.camp == 9 and app.controller.model.state.roster.size() == 5, "restore brings the pre-reset progression back")
	app.controller.new_game()
	check(app.controller.model.state.camp == 1, "reset after restore still starts from the opening state")
	# Stable display fixture, separate from the player's file.
	app.controller.model.state.gold = 1240
	app.controller.model.state.wood = 180
	app.controller.refresh()
	for page in ui.PAGE_NAMES:
		await click(ui.nav[page])
		app._process(0.0)
		# 失败时把现场一起打出来：点击是推到 active_viewport() 的，
		# 只要对话窗还开着，导航点击就全落在对话窗里，看起来像"点不动"。
		check(ui.active_page == page, "page navigation: %s (active=%s dialog=%s modal=%s)" % [
			page, ui.active_page, str(ui.dialog_window.visible), str(ui.modal.visible)])
		check(ui.pages[page].theme == ui.refs.management.theme and ui.floating_status.theme == ui.refs.management.theme and ui.modal.theme == ui.refs.management.theme, "page, window, floating panel and dialog share the samurai theme: " + page)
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
	app.controller.model.camp_clock = 0.0
	app._process(Data.CAMP_PERIOD)
	check(app.controller.model.state.gold == gold_before + Data.camp_gold(int(app.controller.model.state.camp)) and idle(), "camp keeps producing after management closes without starting combat")
	await click(ui.nav.roster)
	ui._select_hero("knight")
	check(ui.active_page == "roster" and ui.management_window.visible and ui.refs.gear_panel.visible, "residence reopens with the member's integrated equipment")
	await click(ui.refs.home)
	check(not ui.management_window.visible, "camp button closes management native window")
	if ui.get_window().size != dock_size or ui.get_window().position != dock_position:
		print("DOCK GEOMETRY expected=",Rect2i(dock_position,dock_size)," actual=",Rect2i(ui.get_window().position,ui.get_window().size))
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
	app._process(Data.CAMP_PERIOD)
	check(app.controller.model.state.gold == gold_before + Data.camp_gold(int(app.controller.model.state.camp)) and ui.floating_status.heading.text.begins_with("正在作战"), "camp production continues without overwriting activity status")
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
	var preferences: Dictionary = ui.window_mode.export_dock_preferences()
	check(not config.has_section_key("display", "dock") and preferences.positions.floating == moved_floating and preferences.positions.camp == moved_camp, "both positions remain in this session without persisting across launches")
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
	check(ui.window_mode.compact and ui.floating_status.visible and window.position == moved_floating, "restoring an in-session snapshot preserves floating mode and position")
	ui.window_mode.restore_dock_preferences({"compact": true, "anchored": false, "positions": {"floating": Vector2i(-50000, -50000)}})
	check(usable.encloses(Rect2i(window.position, window.size)), "obsolete monitor coordinates recover to an accessible floating window")
	ui.window_mode.drag_handler = Callable()
	ui._set_compact(false)
	ui.window_mode.reset_layout()
	await _test_concealed()

func _wait_minimized(window: Window) -> void:
	var deadline := Time.get_ticks_msec()+2000
	while window.mode != Window.MODE_MINIMIZED and Time.get_ticks_msec()<deadline:
		await frame()

func _test_concealed() -> void:
	ui._return_to_camp()
	await frame()
	var window := ui.get_window()
	var original_size := window.size
	var original_position := window.position
	var middle: float = (ui.refs.home.get_global_rect().get_center().x + ui.nav.expedition.get_global_rect().get_center().x) / 2.0
	check(absf(middle - window.content_scale_size.x / 2.0) <= 1.0 and ui.refs.home.position.y == 0.0, "CAMP and BATTLE attach to the top centre of the scene")
	check(ui.refs.gold.position.y < 32 and ui.refs.gold.position.x > ui.nav.expedition.get_global_rect().end.x, "resources sit at the upper right outside the scene")
	check(ui.refs.hide_dock.position.x < ui.nav.roster.position.x, "eye control sits in the left edge rail")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var pixels := window.get_texture().get_image()
		check(pixels.get_pixel(pixels.get_width() / 3, 2).a > 0.99, "continuous paper header covers the former desktop gaps")
		var gap := Vector2(window.size.x / 3.0, 2)
		check(Geometry2D.is_point_in_polygon(gap, window.mouse_passthrough_polygon), "native input region follows the continuous paper header")
	ui._show_help()
	await click(ui.refs.hide_dock)
	check(not ui.window_mode.concealed and ui.modal.visible, "eye button cannot hide the dock behind an active confirmation")
	await key(KEY_ESCAPE)
	await click(ui.refs.hide_dock)
	check(ui.window_mode.concealed and not ui.refs.dock.visible and not ui.management_window.visible, "eye hides the scene")
	# 隐藏后窗口**真的不在屏幕上了**：不是缩成 40×40 的小方块，而是 hide() + 托盘图标。
	await _wait_minimized(window)
	check(window.mode == Window.MODE_MINIMIZED, "hidden mode takes the native window off the desktop instead of shrinking it")
	check(ui.window_mode.indicator != null and ui.window_mode.indicator.visible, "a tray indicator stays behind for recovery")
	var before: int = app.controller.model.state.gold
	app.controller.model.camp_clock = 0.0
	app._process(Data.CAMP_PERIOD)
	check(app.controller.model.state.gold == before + Data.camp_gold(int(app.controller.model.state.camp)) and idle(), "hidden camp keeps producing without starting a battle")
	var preferences: Dictionary = ui.window_mode.export_dock_preferences()
	check(preferences.concealed and preferences.positions.camp == original_position, "hiding preserves the scene's position in preferences")
	# 恢复入口在托盘上：这里直接触发托盘那条信号，等价于点图标。
	ui.window_mode.indicator.pressed.emit()
	await frame()
	check(not ui.window_mode.concealed and ui.refs.dock.visible and window.mode == Window.MODE_WINDOWED and window.position == original_position and window.size == original_size, "tray click restores the full scene and its original geometry")
	check(ui.window_mode.indicator.visible == (OS.get_name() == "macOS"), "macOS keeps its menu bar entry after restoring; other platforms retire the tray icon")
	ui.window_mode.restore_dock_preferences(preferences)
	ui._sync_dock_mode()
	await frame()
	await _wait_minimized(window)
	check(ui.window_mode.concealed and window.mode == Window.MODE_MINIMIZED, "a saved hidden mode boots straight into the tray")
	ui.window_mode.indicator.pressed.emit()
	await frame()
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
		check(ui.get_window().position.x == usable.position.x and ui.get_window().size.x == usable.size.x and ui.get_window().position.y + ui.get_window().size.y == usable.end.y, "camp fills the bottom edge at " + profile[0] + " actual=" + str(Rect2i(ui.get_window().position, ui.get_window().size)) + " usable=" + str(usable))
		var scenery_rect: Rect2 = ui.camp_dock.scenery.get_rect()
		check(scenery_rect.size.x == ui.camp_dock.size.x - ui.camp_dock.RAIL * 2 - 2 and scenery_rect.position.y >= ui.camp_dock.TOP and scenery_rect.end.y <= ui.camp_dock.size.y, "camp scenery fills the scene strip without covering navigation at " + profile[0])
		var groups_fit := true
		var entrances := [ui.nav.roster, ui.nav.forge, ui.nav.camp, ui.nav.achievements, ui.nav.pvp]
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
			# Each display profile tests one reachable action, not cumulative progression.
			app.controller.model.member_by_id("knight").level = 1
			before = 1
			app.controller.refresh()
			ui._select_hero("knight")
			ui.refs.roster_browser.journal_tabs.current_tab=1
			await frame()
			await click(ui.refs.upgrade)
			check(app.controller.model.member_by_id("knight").level == before + 1, "fixed growth action remains reachable at " + profile[0])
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
		var visible_rect: Rect2 = button.get_global_rect()
		var clipped := false
		var parent: Node = button.get_parent()
		while parent != null:
			# Pooled route buttons may extend beyond their deliberately clipped
			# horizontal viewport. Validate the visible part, not the world rect.
			if parent.get_script() == preload("res://scripts/views/expedition_map.gd") and parent.scrolling_route:
				visible_rect=visible_rect.intersection(parent.get_global_rect())
			if parent is ScrollContainer and not parent.get_global_rect().encloses(visible_rect):
				clipped = true
				var clip_rect: Rect2 = parent.get_global_rect()
				var button_rect: Rect2 = visible_rect
				if button_rect.has_area() and (button_rect.position.x < clip_rect.position.x - 1 or button_rect.end.x > clip_rect.end.x + 1):
					good = false
					print("HORIZONTAL CLIP: ", context, " / ", button.text)
			parent = parent.get_parent()
		if visible_rect.has_area() and not clipped and not viewport.grow(1).encloses(visible_rect):
			good = false
			print("OVERFLOW: ", context, " / ", button.text, " / ", button.get_global_rect())
	check(good, "visible buttons fit viewport: " + context)

func capture(filename: String) -> void:
	await frame()
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts")
	var result: Error = active_viewport().get_texture().get_image().save_png("res://.local/artifacts/" + filename)
	check(result == OK, "screenshot " + filename)

func _effect_action_count(gallery: Control, id: String) -> int:
	var total := 0
	for effect in gallery.library.effects(id):
		total += effect.animations.size()
	return total


func _test_achievement_book() -> void:
	var model = app.controller.model
	var original: Dictionary = model.export_state()
	check(ui.nav.has("achievements") and ui.nav.achievements.visible and ui.nav.achievements.caption == "功绩阁", "achievement book has a permanent building entrance")
	check(ui.nav.achievements.art_nodes()[0].texture.get_frame_texture(0).resource_path.contains("/mid/golden_pavilion/"), "achievement hall reuses the existing background pavilion")
	await capture("ui-achievement-camp.png")
	check(ui.achievement_notice.current.is_empty(), "loading progress does not celebrate historical achievements")
	await click(ui.nav.achievements)
	check(ui.active_page == "achievements" and ui.management_window.visible, "camp achievement entrance opens its own management page")
	var book = ui.achievement_page
	check(book.cards.size() == Data.ACHIEVEMENTS.size(), "every achievement has a badge, progress and status card")
	# 美术图标只覆盖**公开**成就。秘闻刻意不进美术清单（文件名就是剧透），
	# 它们靠 badge 自己画的封印显示，未解锁时还要把奖励藏起来。
	var public_ids: Array = []
	for entry in Data.ACHIEVEMENTS:
		if not bool(entry.get("hidden", false)):
			public_ids.append(str(entry.id))
	var designs := {}
	for id in public_ids:
		var badge = book.cards[id].badge
		check(badge.ARTWORK.has(id), "generated samurai artwork exists for " + str(id))
		designs[badge.ARTWORK[id].resource_path] = true
	check(designs.size() == public_ids.size(),
		"all %d public achievements use distinct generated samurai images" % public_ids.size())
	var sealed_ok := true
	var secret_total := 0
	for entry in Data.ACHIEVEMENTS:
		if not bool(entry.get("hidden", false)):
			continue
		secret_total += 1
		var seal: Dictionary = book.cards[str(entry.id)]
		sealed_ok = sealed_ok and seal.badge.secret and not bool(seal.badge.unlocked) \
			and not bool(seal.reward.visible) and not bool(seal.bar.visible) \
			and seal.status.text == "尚未发现"
	check(sealed_ok and secret_total > 0,
		"locked secrets show a seal with no reward and no progress bar")
	ui.reset_achievement_notifications()
	model.state.achievements = []
	model.state.gold = 0
	app.controller.refresh()
	model.state.camp = 10
	model.state.gold = 10000
	model._check_achievements()
	app.controller.refresh()
	ui.tick_display(0)
	await frame()
	var notice = ui.achievement_notice
	check(notice.current.id == "camp_5" and notice.pending.size() == 2, "simultaneous camp and gold unlocks are queued in order")
	app.controller.refresh()
	check(notice.pending.size() == 2, "repeated snapshots do not enqueue the same unlock again")
	check(book.cards.camp_5.badge.is_processing() and not book.cards.level_5.badge.is_processing(), "unlocked seals animate while locked seals stay still")
	await ui.get_tree().create_timer(0.3).timeout
	await capture("ui-achievement-unlock.png")
	ui._return_to_camp()
	ui.tick_display(0)
	await frame()
	check(notice.get_parent() == ui.camp_dock and notice.badge.watched_window == ui.get_window(), "unlock notice and animation follow the active camp viewport")
	ui._set_compact(true)
	ui.tick_display(0)
	await frame()
	check(notice.get_parent() == ui.floating_status, "unlock notices remain accessible in compact mode")
	ui._set_compact(false)
	ui._show_achievements()
	ui.tick_display(0)
	await frame()
	check(notice.badge.watched_window == ui.management_window, "moving notification back reattaches window visibility playback")
	notice.dismiss()
	check(notice.current.id == "camp_10", "dismissing one unlock presents the next queued achievement")
	notice.dismiss()
	check(notice.current.id == "gold_10000", "gold achievement retains its own unlock presentation")
	notice.dismiss()
	check(not notice.visible and notice.current.is_empty(), "notification hides after the entire queue is presented")
	await click(book.stage_boxes[2].button)
	check(not book.cards.camp_5.panel.visible and book.cards.gear_5.panel.visible and book.stage_boxes[2].button.button_pressed, "training category selects its achievements with a persistent active state")
	await frame()
	await capture("ui-achievements-training.png")
	await click(book.stage_boxes[1].button)
	check(book.cards.camp_5.panel.visible and not book.cards.gear_5.panel.visible, "camp category filters the same achievement grid")
	await click(book.stage_boxes[0].button)
	model.state.gold = 0
	app.controller.refresh()
	check(book.cards.gold_10000.badge.unlocked and book.cards.gold_10000.bar.value == 10000, "spending gold keeps its earned seal and completed progress")
	ui.refs.motion.set_pressed_no_signal(true)
	ui._sync_portrait_playback()
	check(not book.cards.camp_5.badge.is_processing(), "reduce motion stops badge animation immediately")
	await capture("ui-achievements.png")
	ui.refs.motion.set_pressed_no_signal(false)
	ui._sync_portrait_playback()
	await key(KEY_6)
	check(ui.active_page == "achievements", "keyboard shortcut 6 opens the achievement book")
	ui._return_to_camp()
	await frame()
	check(not book.cards.camp_5.badge.is_processing(), "hidden management window stops achievement animation")
	ui.reset_achievement_notifications()
	model.restore_state(original)
	app.controller.refresh()
	check(ui.achievement_notice.current.is_empty(), "session replacement clears notification history without replaying unlocks")
