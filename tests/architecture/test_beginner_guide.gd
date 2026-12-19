extends SceneTree
## Headless unit tests for BeginnerGuide evaluation, veteran auto-hide, dismiss, reward claim, and save round-trip.

const BeginnerGuide = preload("res://scripts/contracts/guide/beginner_guide.gd")
const GameModel = preload("res://scripts/models/game_model.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const Preferences = preload("res://scripts/services/preferences_store.gd")
const Controller = preload("res://scripts/controllers/game_controller.gd")
const ExpeditionController = preload("res://scripts/controllers/expedition_controller.gd")
const Provider = preload("res://scripts/models/expedition/expedition_provider.gd")
const ClassModel = preload("res://scripts/models/roster/five_class_model.gd")
const GuideCard = preload("res://scripts/views/shared/shell/beginner_guide_card.gd")
const View = preload("res://scenes/ui/game_view.tscn")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		push_error("FAIL: " + label)


func _run() -> void:
	_test_fresh_progression_and_reward()
	_test_veteran_auto_hide()
	_test_dismiss_and_save_roundtrip()
	await _test_first_login()
	print("BEGINNER_GUIDE_TEST_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_target(guide: GuideCard, target: Control, label: String) -> void:
	var box := target.get_global_rect()
	var card := guide._card.get_global_rect()
	_check(guide.visible and guide._card.visible and guide._spot.encloses(box)
		and not card.intersects(box) and guide._host.refs.management_surface.get_global_rect().encloses(card)
		and guide._shade.mouse_filter == Control.MOUSE_FILTER_IGNORE, label)


func _test_first_login() -> void:
	var path := "user://guide-login-%d" % Time.get_ticks_usec()
	var view := View.instantiate()
	root.add_child(view)
	var model := ClassModel.new(view.services.actions)
	var game := Controller.new(model, SaveStore.new(path + ".json"), Preferences.new(path + ".cfg"), view.services)
	game.awaiting_account = true
	game.attach_view(view, false)
	var page: Control = view.expedition
	var provider := Provider.new(model, 0)
	var expedition := ExpeditionController.new(page, view.floating_status)
	expedition.bind_providers([provider])
	var guide := GuideCard.new()
	view.management_window.add_child(guide)
	guide.setup(game, view, view.services)
	game.beginner_guide_requested.connect(guide.open_after_login, CONNECT_DEFERRED)
	GameModalController.show_welcome(view)
	view.online_requested.emit("finish_welcome", {})
	await process_frame
	_check(not guide.visible and game.awaiting_account, "a form or an invalid login never opens the guide")
	# Supply a successful first login directly to the welcome form without using the network.
	game.online._local_only = false
	game.online._token = "test-only"
	game.online._username = "new-player"
	game.online._pending = "info"
	game.online._completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), '{"revision":0,"stamp":0}'.to_utf8_buffer())
	for i in 6: await process_frame
	_check(not view.modal.visible and view.management_window.visible and view.active_page == "expedition"
		and not provider.run.active(), "welcome closes before the first map opens without starting combat")
	var first := str(page.map_view.locations[0].id)
	var marker: Button = page.map_view.marker_for(first)
	_check_target(guide, marker, "first tip points at the real first landmark")
	guide._set_collapsed(true)
	game._on_fresh_login(true)
	await process_frame
	_check(guide._pill_btn.visible and not guide._shade.visible, "a repeat local login respects collapse")
	guide._pill_btn.pressed.emit()
	marker.pressed.emit()
	for i in 3: await process_frame
	_check_target(guide, page.start_button, "selecting a stage points at departure")
	page.start_requested.emit()
	for i in 5: await process_frame
	var layer_view: Control = page.battle_layer
	_check(layer_view.is_deploying() and not provider.run.active(), "deployment is editable before confirmation")
	var member: Button = layer_view.deploy_bench_row.get_child(0)
	_check_target(guide, member, "a deployed starter can be located from their portrait")
	member.locate_requested.emit(member.hero_id)
	for i in 4: await process_frame
	_check_target(guide, layer_view.deploy_action_button, "the tip follows the relocated fight button")
	layer_view.deploy_action_button.pressed.emit()
	for i in 3: await process_frame
	_check(provider.run.active() and not guide.visible, "only the player's confirmation starts battle and clears the overlay")
	expedition.unbind_provider()
	provider.run.close()
	game.dispose()
	view.queue_free()
	await process_frame
	for suffix in [".cfg", ".json", ".json.bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func _test_fresh_progression_and_reward() -> void:
	var model := GameModel.new()
	var s0 := BeginnerGuide.evaluate_state(model.state)
	_check(bool(s0.visible) and int(s0.completed) == 0 and int(s0.total) == 5, "fresh save shows 0/5 beginner guide")
	_check(String(s0.current_step.id) == "expedition", "first step is expedition")

	# Premature claim rejected
	var early_claim: Dictionary = model.execute("beginner_guide_claim", "")
	_check(not bool(early_claim.get("ok", true)), "cannot claim starter gift before all 5 steps are done")

	# Step 1: clear stage 1
	model.state.cleared.append("stage_001")
	var s1 := BeginnerGuide.evaluate_state(model.state)
	_check(int(s1.completed) == 1 and String(s1.current_step.id) == "roster", "clearing stage 1 advances to roster step")

	# Step 2: level up a hero
	model.state.roster[0].level = 2
	var s2 := BeginnerGuide.evaluate_state(model.state)
	_check(int(s2.completed) == 2 and String(s2.current_step.id) == "camp", "leveling a hero advances to camp step")

	# Step 3: upgrade camp to Lv 2
	model.state.camp = 2
	var s3 := BeginnerGuide.evaluate_state(model.state)
	_check(int(s3.completed) == 3 and String(s3.current_step.id) == "workshop", "camp Lv 2 advances to workshop step")

	# Step 4: workshop activity
	model.state.forge.stats.smelts = 1
	var s4 := BeginnerGuide.evaluate_state(model.state)
	_check(int(s4.completed) == 4 and String(s4.current_step.id) == "social", "forge activity advances to social step")

	# Step 5: visit social/pvp
	var visit_res: Dictionary = model.execute("beginner_guide_visit", "")
	_check(bool(visit_res.get("ok", false)), "beginner_guide_visit action succeeds")
	var s5 := BeginnerGuide.evaluate_state(model.state)
	_check(bool(s5.all_done) and int(s5.completed) == 5 and bool(s5.visible), "all 5 steps done and reward ready to claim")

	# Claim reward once
	var gold_before := int(model.state.gold)
	var wood_before := int(model.state.wood)
	var claim_res: Dictionary = model.execute("beginner_guide_claim", "")
	_check(bool(claim_res.get("ok", false)), "claiming starter gift succeeds after all 5 steps")
	_check(int(model.state.gold) == gold_before + BeginnerGuide.REWARD_GOLD, "grants exact starter gold")
	_check(int(model.state.wood) == wood_before + BeginnerGuide.REWARD_WOOD, "grants exact starter wood")
	var after_claim := BeginnerGuide.evaluate_state(model.state)
	_check(bool(after_claim.reward_claimed) and not bool(after_claim.visible), "guide hides after claiming starter gift")

	# Double claim rejected
	var second_claim: Dictionary = model.execute("beginner_guide_claim", "")
	_check(not bool(second_claim.get("ok", true)), "cannot claim starter gift twice")


func _test_veteran_auto_hide() -> void:
	var model := GameModel.new()
	for i in range(1, 6):
		model.state.cleared.append("stage_%03d" % i)
	var summary := BeginnerGuide.evaluate_state(model.state)
	_check(not bool(summary.visible), "veteran saves with >= 5 cleared stages auto-hide beginner guide")


func _test_dismiss_and_save_roundtrip() -> void:
	var model := GameModel.new()
	var dismiss_res: Dictionary = model.execute("beginner_guide_dismiss", "")
	_check(bool(dismiss_res.get("ok", false)), "beginner_guide_dismiss succeeds")
	_check(not bool(BeginnerGuide.evaluate_state(model.state).visible), "dismissed guide stays hidden")

	var path := "user://beginner-guide-test-%d.json" % Time.get_ticks_usec()
	var store := SaveStore.new(path)
	var ok := store.write(model.export_state()) == OK
	var reloaded := SaveStore.new(path).read()
	_check(ok and not reloaded.is_empty(), "save with beginner guide flags writes and reloads cleanly")
	_check(bool(reloaded.get("camp_hub", {}).get("guide_dismissed", false)), "guide_dismissed persists across save/load")
	for suffix in ["", ".bak", ".tmp", ".damaged"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
