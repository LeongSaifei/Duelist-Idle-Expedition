extends SceneTree
const Level = preload("res://tools/battle_lab/pve/pve_level.gd")
const Sim = preload("res://tools/battle_lab/pve/pve_sim.gd")
const Config = preload("res://tools/battle_lab/pve/compat_config.gd")
const ROOT := "res://tools/battle_lab/pve/data/"
var checks := 0
var failures: Array[String] = []
var games: Array = []
var out_path := "user://tank_lesson.json"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out_path = arg.substr(6)
	call_deferred("run")
func check_case(name: String, ok: bool) -> void:
	checks += 1
	if not ok: failures.append(name)
	print("PASS " if ok else "FAIL ", name)
func run() -> void:
	var loaded := Level.load_level(ROOT+"levels/tutorial_01_tank.json")
	check_case("lesson:valid", loaded.errors.is_empty())
	if not loaded.errors.is_empty():
		quit(1)
		return
	var level: Dictionary = loaded.level
	check_case("lesson:two_waves", level.waves.size() == 2)
	check_case("lesson:six_players", level.rules.max_units == 6)
	check_case("lesson:lives_and_timeout", level.rules.revives == 2 and level.rules.revive_delay == 5.0 and level.rules.timeout == 180.0)
	var cells := 0
	for row in level.map.deployment: cells += String(row).count("1")
	check_case("lesson:twenty_four_deployment_cells", cells == 24)
	check_case("lesson:durable_not_burst_enemies", level.enemy_templates.raider.stats.hp >= 150 and level.enemy_templates.raider.stats.damage <= 40 and level.enemy_templates.raider.stats.attack_interval <= 1.2)
	var classes := Config.classes()
	check_case("roles:warrior_stands_closer", classes.warrior.range < classes.tank.range)
	check_case("roles:current_defaults", is_equal_approx(classes.tank.hp, 400.0) and is_equal_approx(classes.warrior.range, 0.3) and is_equal_approx(classes.mage.range, 2.4) and is_equal_approx(classes.archer.range, 3.2))
	check_case("lesson:double_wall_eight_rows", level.map.height == 8 and level.map.terrain[3] == "...#####..." and level.map.terrain[4] == "...#####...")
	var corners_ok := true
	for record in level.spawns:
		corners_ok = corners_ok and int(record.cell[0]) == 10 and int(record.cell[1]) in [0, 1, 2, 5, 6, 7]
	check_case("lesson:six_spawn_cells", corners_ok)
	var lanes: Dictionary = {}
	for record in level.spawns:
		var key := String(record.wave) + ":" + str(record.time) + ":" + String(record.template_id) + ":" + str(record.count)
		var counts: Vector2i = lanes.get(key, Vector2i.ZERO)
		if int(record.cell[1]) < 3: counts.x += 1
		else: counts.y += 1
		lanes[key] = counts
	var synchronized := true
	for counts in lanes.values(): synchronized = synchronized and counts.x == counts.y
	check_case("lesson:both_waves_synchronized", synchronized)
	var total := 0
	for record in level.spawns: total += int(record.count)
	var first_roster: Array = []
	for name in ["roster_tutorial_01_tank", "roster_tutorial_01_tank_archer", "roster_tutorial_01_tank_double_tank_mage", "roster_tutorial_01_tank_double_tank_archer"]:
		var roster := Level.load_roster(ROOT+"rosters/"+name+".json",level)
		check_case(name+":valid_six", roster.errors.is_empty() and roster.placements.size() == 6)
		if not roster.errors.is_empty(): continue
		if first_roster.is_empty(): first_roster = roster.placements
		var sim := Sim.new()
		var errors := sim.start_level(level,roster.placements)
		check_case(name+":starts", errors.is_empty())
		if not errors.is_empty(): continue
		while sim.get_status() == "running":
			sim.step()
			sim.drain_events()
		var snapshot := sim.snapshot()
		games.append({"roster":name,"result":sim.get_result(),"time":snapshot.time,"kills":snapshot.killed_enemies})
		# 用户手调数值后胜负只记录，不再要求旧示例全部获胜。
		check_case(name+":finishes", sim.get_result() in ["victory", "defeat"] )
		check_case(name+":result_consistent", snapshot.killed_enemies <= total and (sim.get_result() != "victory" or (snapshot.killed_enemies == total and snapshot.wave_results.size() == 2)))
		check_case(name+":not_time_gate", snapshot.time < level.rules.timeout)
	var tester = load("res://tools/battle_lab/pve/pve_tester.gd").new()
	root.add_child(tester)
	tester.set_process(false)
	check_case("ui:load_lesson", tester.load_level_path(ROOT+"levels/tutorial_01_tank.json").is_empty())
	var hud_text: String = tester._class_defaults_text()
	check_case("ui:current_stats", hud_text.contains("HP400") and hud_text.contains("射程0.3") and hud_text.contains("射程2.4") and hud_text.contains("射程3.2"))
	tester._on_sample_roster_pressed()
	check_case("ui:quick_deploy_six_recommended", tester.current_placements() == first_roster)
	root.remove_child(tester)
	tester.free()
	var file := FileAccess.open(out_path,FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify({"checks":checks,"failures":failures,"games":games},"  ",true,true))
	print("TANK LESSON ",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
