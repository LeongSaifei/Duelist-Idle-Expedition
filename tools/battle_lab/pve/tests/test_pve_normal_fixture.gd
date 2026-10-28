extends SceneTree
const LEVEL_PATH := "res://tools/battle_lab/pve/data/levels/hard_7x10_6v10.json"
const SOURCE := "res://tools/battle_lab/fixtures/normal_7x10_6v10.json"
const COPY := "res://tools/battle_lab/pve/fixtures/normal_7x10_6v10.json"
const ROSTER := "res://tools/battle_lab/pve/data/rosters/roster_hard_7x10_6v10.json"
var checks := 0
var failures: Array[String] = []
var out_path := "user://normal_fixture.json"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out_path = arg.substr(6)
	call_deferred("run")

func check_case(label: String, ok: bool) -> void:
	checks += 1
	if not ok: failures.append(label)
	print("PASS " if ok else "FAIL ", label)

func run() -> void:
	var level_script = load("res://tools/battle_lab/pve/pve_level.gd")
	var config = load("res://scripts/battle_core/point_circle/config.gd")
	var compat = load("res://tools/battle_lab/pve/compat_config.gd")
	var source: Dictionary = config.load_file(SOURCE).data
	check_case("copy:byte_identical", FileAccess.get_file_as_bytes(SOURCE) == FileAccess.get_file_as_bytes(COPY))
	var loaded: Dictionary = level_script.load_level(LEVEL_PATH)
	check_case("level:valid", loaded.errors.is_empty())
	var level: Dictionary = loaded.level
	check_case("map:terrain", source.map.terrain == level.map.terrain)
	check_case("map:dimensions", source.map.width == level.map.width and source.map.height == level.map.height)
	for y in range(10):
		var expected := String(source.map.deployment[y]).replace("2", "0")
		check_case("map:deployment_%d" % y, level.map.deployment[y] == expected)
	var defaults: Dictionary = compat.classes()
	for class_id in source.classes:
		var expected: Dictionary = compat.point_to_legacy(source.classes[class_id])
		var actual: Dictionary = level.enemy_templates[class_id].stats
		for field in expected:
			check_case("stats:%s/%s" % [class_id, field], absf(float(expected[field]) - float(actual[field])) < 1e-7)
			check_case("players:%s/%s" % [class_id, field], absf(float(expected[field]) - float(defaults[class_id][field])) < 1e-7)
	var red: Array = []
	var blue: Dictionary = {}
	for placement in source.placements:
		if placement.team == "red": red.append({"id": placement.id, "team": "red", "class_id": placement.class_id, "position": placement.position})
		else: blue[placement.id] = placement
	check_case("spawns:ten", level.spawns.size() == 10)
	for record in level.spawns:
		var expected: Dictionary = blue.get(record.id, {})
		var center := Vector2(float(record.cell[0]) + 0.5, float(record.cell[1]) + 0.5)
		check_case("spawns:" + String(record.id), not expected.is_empty() and record.template_id == expected.class_id and center == expected.position and record.time == 0.0 and record.count == 1 and record.interval == 0.0)
	var roster: Dictionary = level_script.load_roster(ROSTER, level)
	check_case("roster:valid", roster.errors.is_empty() and roster.placements == red)
	check_case("rules:matching", level.rules.max_units == 6 and level.rules.revives == 0 and level.rules.timeout == source.options.timeout and level.rules.default_seed == source.options.random_seed)
	var sim = load("res://tools/battle_lab/pve/pve_sim.gd").new()
	check_case("sim:starts", sim.start_level(level, roster.placements).is_empty())
	sim.step()
	var spawned := 0
	for event in sim.drain_events():
		if event.type == "spawn":
			spawned += 1
			var original_id := String(event.unit_id).trim_prefix("__enemy/").trim_suffix("/0")
			check_case("runtime_spawn:" + original_id, blue.has(original_id) and event.position == blue[original_id].position)
	check_case("runtime_spawn:ten", spawned == 10)
	var tester = load("res://tools/battle_lab/pve/pve_tester.gd").new()
	root.add_child(tester)
	tester.set_process(false)
	check_case("ui:res_load", tester.load_level_path(LEVEL_PATH).is_empty())
	check_case("ui:restores_red_six", tester.current_placements() == red)
	check_case("ui:matching_seed", tester.current_seed() == source.options.random_seed)
	check_case("ui:absolute_load", tester.load_level_path(ProjectSettings.globalize_path(LEVEL_PATH)).is_empty() and tester.current_placements() == red)
	root.remove_child(tester)
	tester.free()
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify({"checks": checks, "failures": failures}, "  ", true, true))
	print("NORMAL FIXTURE ", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
