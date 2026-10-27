extends SceneTree
const Config = preload("res://scripts/battle_core/battle_config.gd")
const Sim = preload("res://scripts/battle_core/battle_sim.gd")
var failures := 0
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS EDGE: " + label)
	else:
		failures += 1
		push_error("FAIL EDGE: " + label)
func _initialize() -> void:
	var defs := Config.classes()
	var map := {"id":"deadline", "name":"Deadline", "width":5, "height":1, "deployment":["10002"]}
	var units := [
		{"id":"r", "team":"red", "class_id":"mage", "position":Vector2(0.5,0.5)},
		{"id":"b", "team":"blue", "class_id":"warrior", "position":Vector2(4.5,0.5)}
	]
	defs.mage.windup = 0.1
	defs.mage.range = 10.0
	defs.mage.projectile_speed = 1000.0
	defs.mage.damage = 100.0
	defs.warrior.hp = 1.0
	defs.warrior.damage = 0.0
	defs.warrior.move_speed = 0.01
	var model := Sim.new()
	check(model.start(map,units,defs,{"timeout":8.0*Sim.STEP}).is_empty(), "deadline match starts")
	for i in range(8): model.step()
	check(model.snapshot().status == "finished" and model.snapshot().result == "draw", "deadline takes precedence over a lethal hit at the same final step")
	var events := model.drain_events()
	var results := 0
	for event in events:
		if event.type == "result": results += 1
	check(results == 1, "deadline publishes exactly one result")
	var stable: Dictionary = model.snapshot()
	var invalid_map := map.duplicate(true)
	invalid_map.width = {"invalid":true}
	check(not model.start(invalid_map,units,defs).is_empty(), "malformed map rejected without runtime conversion error")
	check(model.snapshot() == stable, "malformed map preserves prior result")
	var invalid_defs := defs.duplicate(true)
	invalid_defs.mage.radius = {"invalid":true}
	check(not model.start(map,units,invalid_defs).is_empty(), "malformed class rejected without runtime conversion error")
	check(model.snapshot() == stable, "malformed class preserves prior result")
	# Binary-exact geometry: distance difference is exactly epsilon, so strict < excludes it.
	var tie_map := {"id":"strict", "name":"Strict epsilon", "width":3,"height":3,"deployment":["020","210","000"]}
	var tie_defs := Config.classes()
	for key in tie_defs:
		tie_defs[key].radius = 0.25
		tie_defs[key].range = 20.0
		tie_defs[key].damage = 0.0
	tie_defs.tank.radius = 0.1875
	var tie_units := [
		{"id":"r", "team":"red", "class_id":"archer", "position":Vector2(1.5,1.5)},
		{"id":"b_near", "team":"blue", "class_id":"warrior", "position":Vector2(1.5,0.5)},
		{"id":"b_boundary", "team":"blue", "class_id":"tank", "position":Vector2(0.5,1.5)}
	]
	var strict_ok := true
	for seed in range(64):
		var tie_model := Sim.new()
		if not tie_model.start(tie_map,tie_units,tie_defs,{"random_seed":seed,"target_epsilon":0.0625}).is_empty():
			strict_ok = false
		tie_model.step()
		for unit in tie_model.snapshot().units:
			if unit.id == "r" and unit.target_id != "b_near": strict_ok = false
	check(strict_ok, "distance difference exactly epsilon is excluded across 64 seeds")
	print("EDGE RESULT: %d checks, %d failures" % [checks,failures])
	quit(failures)
