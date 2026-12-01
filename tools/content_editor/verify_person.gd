extends SceneTree
## Resolve a saved entry through the same catalogs used by the game.
const Names = preload("res://scripts/models/roster/character_names.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")
const Codex = preload("res://scripts/models/codex/codex.gd")
const Neighbors = preload("res://scripts/models/neighbors/camp_npcs.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(1)
		return
	var key := args[1]
	var result := {}
	match args[0]:
		"neighbors":
			var npc := Neighbors.npc_of(key)
			if npc.is_empty():
				quit(1)
				return
			result.gift = Neighbors.contextual_line(key, {}, "gift")
			result.personality = String(npc.get("personality", ""))
			result.unlock_camp = npc.unlock_camp
		"humans":
			result.name = Names.title(key)
			result.job = Data.archetype_for_visual(key)
			result.registered = key in Data.all_human_visuals()
		"monsters":
			result.name = Names.title(key)
			result.stages = []
			for i in Expedition.total_stages():
				for entry in Codex.stage_monster_entries(i):
					if entry.visual == key:
						result.stages.append("stage_%03d" % (i + 1))
		_:
			quit(1)
			return
	print(JSON.stringify(result))
	quit(0)
