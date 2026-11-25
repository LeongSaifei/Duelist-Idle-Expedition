extends RefCounted

const Game = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Provider = preload("res://scripts/models/expedition_provider.gd")
const Controller = preload("res://scripts/controllers/expedition_controller.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")

func run(tree: SceneTree, check: Callable) -> void:
	var game := Game.instantiate()
	tree.root.add_child(game)
	var model := Model.new()
	model.state.camp = 12
	model.state.party = ["knight", "ranger"]
	model.state.party_b = []
	model.state.cleared = [Expedition.stage_id_at(0)]
	var a := Provider.new(model, 0)
	var b := Provider.new(model, 1)
	a.peers = [a, b]
	b.peers = [a, b]
	var page = game.expedition
	var controller := Controller.new(page, game.floating_status)
	controller.bind_providers([a, b])
	var requests: Array = []
	game.action_requested.connect(func(action, id):
		requests.append([action, id])
		model.execute(action, id)
		game.render(model.snapshot()))
	model.changed.connect(func(): game.render(model.snapshot()))
	game.render(model.snapshot())
	await tree.process_frame

	game._navigate("expedition")
	page.team_cards[1].pressed.emit()
	b.request_stage(Expedition.stage_id_at(1))
	page.team_button.pressed.emit()
	var lineup = game.refs.roster_browser.lineup
	check.call(game.active_page == "roster" and game.roster_team == 1 and lineup.members.is_empty(),
		"party: map opens the empty second team in the residence")
	check.call(not lineup.can_deploy(_drag("ranger", "roster")),
		"party: a member held by the first team is unavailable to team two")
	lineup.reserve_filter.button_pressed = true
	var visible_ids: Array = []
	for card in game.roster_cards.values():
		if card.visible:
			visible_ids.append(card.member_id)
	check.call(visible_ids == ["cleric"], "party: reserve filter shows only unassigned recruits")
	lineup.request_deploy(_drag("cleric", "roster"))
	check.call(requests == [["party", "cleric@1"]] and model.party_of(1) == ["cleric"]
		and model.party_of(0) == ["knight", "ranger"], "party: deploying from the residence targets only team two")
	await tree.process_frame
	check.call(lineup.reserve_filter.is_visible_in_tree() and lineup.reserve_filter.button_pressed
		and game.refs.selection_empty.visible, "party: the reserve filter remains visible when its last result is assigned")
	lineup.reserve_filter.button_pressed = false
	check.call(game.roster_filter == 1 and not game.refs.selection_empty.visible,
		"party: exiting the empty reserve filter restores recruited members")
	var index = game.refs.roster_browser.index_view
	check.call(index.can_recall(_drag("cleric", "lineup")), "party: residence accepts a recall from the second team")
	index._drop_data(Vector2.ZERO, _drag("cleric", "lineup"))
	check.call(model.party_of(1).is_empty(), "party: the last member of team two can be recalled")
	game._select_hero("cleric")
	lineup.member_action.pressed.emit()
	check.call(model.party_of(1) == ["cleric"], "party: the explicit join button fills team two")
	game._navigate("expedition")
	check.call(page.selected_team == 1 and b.stage_index == 1 and page.party_entries.size() == 1
		and page.party_entries[0].id == "cleric", "party: returning to the map shows the same team and selected destination")
	check.call(not page.party_cards[0]._can_drop_data(Vector2.ZERO, _drag("ranger", "roster")),
		"party: map portraits cannot accept roster edits")

	page.team_cards[0].pressed.emit()
	a.request_stage(Expedition.stage_id_at(0))
	page.start_requested.emit()
	check.call(page.viewing_team == 0 and model.expedition_party_locked(0),
		"party: starting manually focuses and locks the first team")
	page._on_tab_viewed(-1)
	a.request_stage(Expedition.stage_id_at(1))
	check.call(a.run.active() and a.stage_index == 0, "party: clicking another stage cannot restart a busy team")
	check.call(not model.execute("party", "ranger").ok and not model.toggle_party("ranger")
		and not model.execute("party_slot", "ranger@0").ok,
		"party: all model commands reject edits to a fighting team")
	check.call(not model.execute("party", "ranger@1").ok and not model.execute("party_slot", "ranger@0@1").ok,
		"party: both join paths reject a fighter already assigned to the other team")
	page.team_cards[1].pressed.emit()
	page.start_requested.emit()
	check.call(a.run.active() and b.run.active() and page.viewing_team == 1
		and a.run._party == ["knight", "ranger"] and b.run._party == ["cleric"],
		"party: two distinct lineups fight concurrently")
	game._open_party_management(0, "ranger")
	check.call(lineup.member_action.disabled and not index.can_recall(_drag("ranger", "lineup")),
		"party: the residence disables removal while a member is fighting")
	game._navigate("expedition")
	page._on_tab_viewed(0)
	page.abort_requested.emit()
	check.call(not a.run.active() and not model.expedition_party_locked(0)
		and b.run.active() and model.expedition_party_locked(1),
		"party: retreating on one tab releases only that team")
	check.call(model.execute("party", "ranger").ok and not model.execute("party", "ranger@1").ok,
		"party: an idle team can release a member but a fighting team cannot accept one")
	game._close_management()
	check.call(not b.run.active() and not model.expedition_party_locked(1),
		"party: explicitly closing the expedition window stops the remaining team")
	check.call(model.execute("party", "ranger@1").ok, "party: after retreat the transfer can complete")
	check.call(not model.execute("party", "knight").ok, "party: team one keeps an eligible member")
	check.call(model.execute("party_slot", "ranger@0@1").ok and model.party_of(1) == ["ranger", "cleric"],
		"party: a same-team slot drop reorders members without duplicating them")
	a.request_start()
	var saved := SaveStore.validate(model.export_state())
	check.call(saved.get("party", []) == ["knight"] and saved.get("party_b", []) == ["ranger", "cleric"]
		and not saved.has("_expedition_party_locks"), "party: save keeps both teams without transient expedition locks")
	a.abort_run()
	a._settle({"result": "victory", "elapsed": 5.0, "wave": 2, "waves": 3})
	check.call(a._repeat_clock > 0.0 and model.expedition_party_locked(0)
		and not model.execute("party_slot", "ranger@0").ok,
		"party: automatic continuation reserves the team throughout settlement")
	a.settle_map()
	check.call(not model.expedition_party_locked(0) and a._repeat_clock == 0.0,
		"party: ending the countdown releases the saved lineup")
	controller.unbind_provider()
	a.reset_session()
	b.reset_session()
	a.peers.clear()
	b.peers.clear()
	game.queue_free()
	await tree.process_frame


func _drag(id: String, source: String) -> Dictionary:
	return {"kind": "roster_member", "id": id, "source": source}
