extends SceneTree

const Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const Run := preload("res://tools/battle_lab/pve_v2/v2_run.gd")
const DATA := "res://tools/battle_lab/pve_v2/data/"
const ID := "intro_v2_01_first_deploy"

func _initialize() -> void:
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "levels/" + ID + ".json"))
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "rosters/" + ID + "_example.json"))
	var setup := Level.engine_setup(level, Level.runtime_placements(level, roster.placements))
	var run := Run.new()
	var errors := run.begin(setup)
	if not errors.is_empty():
		printerr(errors)
		quit(1)
		return
	for batch in 200:
		if run.pump(60, []):
			break
	var stats: Dictionary = run.get("_navigation_cache").stats()
	print("PvE v2 intro: ", run.result(), " ", stats)
	quit(0 if run.result() == "victory" and stats.builds == 1 and stats.restores == 2 else 1)
