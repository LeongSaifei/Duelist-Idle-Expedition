extends SceneTree
## Compile the laboratory's validated point definitions into one exportable, read-only catalogue.
const Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const SOURCE := "res://tools/battle_lab/pve_v2/data/levels/"
const OUTPUT := "res://data/expedition/training.json"
const LESSONS := {
	"intro_v2_01_first_deploy": "art_hay_meadow",
	"intro_v2_02_frontline": "art_summer_grove",
	"intro_v2_03_across_wall": "art_overgrown",
	"intro_v2_04_splash": "art_autumn_court",
	"intro_v2_05_two_lanes": "art_river_sanctuary",
	"intro_v2_06_spread": "art_spring_shrine",
	"intro_v2_07_hold_position": "art_frost_forest",
	"intro_v2_08_detour": "art_snow_pass",
	"intro_v2_09_flank": "art_wind_steppe",
	"intro_v2_10_guard_post": "art_ashen_fortress",
	"tutorial_v2_00_targeting": "art_shrine",
	"tutorial_v2_01_mage": "art_crystal_depths",
	"tutorial_v2_02_archer_lanes": "art_basalt_rift",
	"tutorial_v2_03_tank": "art_fossil_quarry",
	"tutorial_v2_04_warrior": "art_kiln_yard",
	"cave_9x9_A4": "art_fungal_karst",
	"artillery_boss_approaches": "art_ashen_fortress",
	"mage_boss_crossroads": "art_crystal_depths",
	"priest_boss_mirror_court": "art_moonlit_shrine",
	"tank_boss_green_bastion": "art_overgrown",
	"warrior_boss_totems": "art_cinder_caldera"
}

static func _pack(definitions: Dictionary) -> Dictionary:
	var result := definitions.duplicate(true)
	for key: String in result:
		var size: Vector2 = result[key].body_size
		result[key].body_size = [size.x, size.y]
	return result


static func build() -> Dictionary:
	var catalogue := {"classes": _pack(Level.point_classes()), "lessons": []}
	for id: String in LESSONS:
		var data := Level.load_level(SOURCE + id + ".json")
		if not data.errors.is_empty():
			push_error(str(id, data.errors))
			return {}
		var setup := Level.engine_setup(data.level, [], {"allow_empty_placement": true})
		if not setup.errors.is_empty():
			push_error(str(id, setup.errors))
			return {}
		var waves := []
		for wave: Dictionary in setup.waves:
			var enemies := []
			for enemy: Dictionary in wave.enemies:
				var unit := {"unit_id": enemy.unit_id, "template_id": enemy.template_id,
					"class_id": enemy.class_id, "cell": [enemy.cell.x, enemy.cell.y], "fixed": enemy.fixed}
				if enemy.has("boss"): unit.boss = enemy.boss
				enemies.append(unit)
			waves.append({"id": wave.id, "enemies": enemies})
		catalogue.lessons.append({"id": id, "theme": LESSONS[id], "map": setup.map, "rules": setup.rules,
			"templates": _pack(setup.templates), "waves": waves})
	return catalogue


func _initialize() -> void:
	var data := build()
	if data.is_empty():
		quit(1)
		return
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_line(JSON.stringify(data, "  ", true, true))
	file.close()
	quit()
