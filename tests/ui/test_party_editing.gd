extends RefCounted

const Game = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")
const Provider = preload("res://scripts/models/expedition/expedition_provider.gd")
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
	var refresh := func(): game.render(model.snapshot())
	model.changed.connect(refresh)
	game.render(model.snapshot())
	await tree.process_frame

	game._navigate("expedition")
	page.team_cards[1].pressed.emit()
	b.request_stage(Expedition.stage_id_at(1))
	page.start_requested.emit()
	await tree.process_frame
	check.call(game.active_page == "expedition" and page.viewing_team == 1 and b._deploying and model.party_of(1).is_empty(),
		"party: empty second team enters in-stage deployment directly without map formation drawer")
	# New bench contract: in-stage bench strictly lists only current team's members (never Team 1 or unassigned heroes).
	var bench_row: HBoxContainer = page.battle_layer.deploy_bench_row
	var has_team1_member := false
	for card in bench_row.get_children():
		if card.get("hero_id") == "ranger":
			has_team1_member = true
			break
	check.call(not has_team1_member and bench_row.get_child_count() == 0,
		"party: empty second team in-stage bench excludes Team 1 and unassigned heroes")
	page.deployment_cancel_requested.emit()
	check.call(page.selected_team == 1 and b.stage_index == 1 and page.viewing_team == -1,
		"party: cancelling deployment keeps the same team and selected destination on the map")

	# Assign cleric to Team 2 via roster action, then verify in-stage bench lists cleric and allows recall/redeploy.
	check.call(model.execute("party_assign", "cleric@1@-1").ok and model.party_of(1) == ["cleric"] and model.party_of(0) == ["knight", "ranger"],
		"party: assigning cleric into team two keeps team one intact")
	page.team_cards[1].pressed.emit()
	page.start_requested.emit()
	await tree.process_frame
	var cleric_card: Button = null
	for card in page.battle_layer.deploy_bench_row.get_children():
		if card.get("hero_id") == "cleric":
			cleric_card = card
			break
	check.call(cleric_card != null and cleric_card._name_tag.text == model.hero_of("cleric").name,
		"party: assigned team two member appears on in-stage bench card with correct name")
	page.deployment_recall_requested.emit("cleric")
	check.call(not b._deploy_cells.has("cleric") and model.party_of(1) == ["cleric"],
		"party: recalling a member from the board keeps them on team two's in-stage bench")
	page.deployment_bench_quick_requested.emit("cleric")
	check.call(b._deploy_cells.has("cleric") and model.party_of(1) == ["cleric"],
		"party: quick bench deploy places team two's recalled member back onto the board")
	page.deployment_cancel_requested.emit()

	page.team_cards[0].pressed.emit()
	a.request_stage(Expedition.stage_id_at(0))
	page.start_requested.emit()
	check.call(page.viewing_team == 0 and a._deploying and not model.expedition_party_locked(0),
		"party: starting manually enters deployment editable before combat starts")
	page.deployment_confirm_requested.emit()
	check.call(a.run.active() and not a._deploying and model.expedition_party_locked(0),
		"party: confirming deployment locks and starts combat for the first team")
	page._on_tab_viewed(-1)
	a.request_stage(Expedition.stage_id_at(1))
	check.call(a.run.active() and a.stage_index == 0, "party: clicking another stage cannot restart a busy team")
	check.call(not model.execute("party", "ranger").ok and not model.toggle_party("ranger")
		and not model.execute("party_slot", "ranger@0").ok,
		"party: all model commands reject edits to a fighting team")
	check.call(not model.execute("party", "ranger@1").ok and not model.execute("party_slot", "ranger@0@1").ok,
		"party: both join paths reject a fighter already assigned to the other team")
	check.call(page.team_button.disabled and not page.formation.visible,
		"party: expedition formation drawer is locked while that team is fighting")
	page.team_cards[1].pressed.emit()
	page.start_requested.emit()
	page.deployment_confirm_requested.emit()
	check.call(a.run.active() and b.run.active() and page.viewing_team == 1
		and a.run._party == ["knight", "ranger"] and b.run._party == ["cleric"],
		"party: two distinct lineups fight concurrently")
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
	model.changed.disconnect(refresh)
	game.queue_free()
	await tree.process_frame


func _drag(id: String, source: String) -> Dictionary:
	return {"kind": "roster_member", "id": id, "source": source}
