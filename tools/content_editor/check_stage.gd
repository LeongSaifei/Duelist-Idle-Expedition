extends SceneTree
## Validate a temporary draft with the same placement and art rules as a live expedition.
const ExpeditionCatalog = preload("res://scripts/models/expedition/expedition_catalog.gd")
const StageFiles = preload("res://scripts/models/expedition/expedition_stage_files.gd")
const Art = preload("res://scripts/battle_art/board_art_config.gd")
const Library = preload("res://scripts/battle_art/board_art_library.gd")
const Board = preload("res://tools/battle_lab/ui/board.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		quit(1)
		return
	var folder := args[0]
	var stage_id := args[1]
	var index := stage_id.trim_prefix("stage_").to_int() - 1
	var source: Dictionary = StageFiles.read(folder.path_join("source.json"))
	var issues: Array[String] = []
	var campaign: Dictionary = source.get("data/expedition/campaign.json", {})
	var layouts: Dictionary = source.get("data/expedition/layouts.json", {})
	var schema := StageFiles.read("res://data/gameplay_schema.json")
	var prepared := StageFiles.prepare(campaign, layouts, issues, schema.expedition_wave,
		func(path: String) -> Dictionary: return source.get(path.trim_prefix("res://"), {}))
	if not issues.is_empty():
		print("\n".join(issues))
		quit(1)
		return
	var map_id := ExpeditionCatalog.layout_id(prepared, index)
	var map := Library.with_appearance(prepared.maps[map_id], campaign.stage_records[stage_id].art)
	issues = Art.validate(map)
	if not issues.is_empty():
		print("\n".join(issues))
		quit(1)
		return
	if args.size() == 3 and args[2] == "render":
		var viewport := SubViewport.new()
		viewport.size = Vector2i(800, 500)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var board := Board.new()
		viewport.add_child(board)
		board.size = Vector2(800, 500)
		board.art_mode = "art"
		board.set_view(map, {}, [], false, "")
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		if viewport.get_texture().get_image().save_png(folder.path_join("board.png")) != OK:
			quit(1)
			return
	print("STAGE_VALID")
	quit(0)
