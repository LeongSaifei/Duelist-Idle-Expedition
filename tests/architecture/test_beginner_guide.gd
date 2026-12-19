extends SceneTree
## Headless unit tests for BeginnerGuide evaluation, veteran auto-hide, dismiss, reward claim, and save round-trip.

const BeginnerGuide = preload("res://scripts/contracts/guide/beginner_guide.gd")
const GameModel = preload("res://scripts/models/game_model.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")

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
	var current := preload("res://scripts/models/roster/five_class_model.gd").new()
	var snap := {"forge": {"instant":true, "smelt_job":{}, "stats":{}}}
	_check(not BeginnerGuide.evaluate_snapshot(snap).steps[3].done, "empty queue cannot complete workshop")
	current.state.gold = 10
	current.state.materials.iron = 12
	_check(current.execute("five_exchange","iron@dust").ok and BeginnerGuide.evaluate_state(current.state).steps[3].done, "instant conversion counts")
	_test_veteran_auto_hide()
	_test_dismiss_and_save_roundtrip()
	print("BEGINNER_GUIDE_TEST_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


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
