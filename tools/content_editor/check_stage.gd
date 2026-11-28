extends SceneTree
## Validate a temporary draft with the same placement and art rules as a live expedition.
const ExpeditionCatalog = preload("res://scripts/models/expedition_catalog.gd")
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
	var campaign: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("campaign.json")))
	var layouts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("layouts.json")))
	var issues: Array[String] = []
	var prepared := ExpeditionCatalog.prepare_layouts(campaign, layouts, issues)
	ExpeditionCatalog.validate(campaign, prepared, issues)
	if not issues.is_empty():
		print("\n".join(issues))
		quit(1)
		return
	var map_id := ExpeditionCatalog.layout_id(prepared, index)
	var map := Library.apply_to_map(prepared.maps[map_id], stage_id, folder.path_join("assignments.json"))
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
