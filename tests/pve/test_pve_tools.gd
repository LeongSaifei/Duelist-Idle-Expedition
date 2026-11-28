extends SceneTree
const Level = preload("res://tools/pve/scripts/pve_level.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS TOOLS: " + label)
	else: failures += 1; push_error("FAIL TOOLS: " + label)
func _initialize() -> void:
	call_deferred("run")
	create_timer(45.0).timeout.connect(func(): push_error("PvE tools watchdog"); quit(1))
func capture(path: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(path)==OK,"saved graphical evidence: "+path)
func cell_screen(board, cell: Vector2i) -> Vector2:
	return board.global_position + board._board_origin() + (Vector2(cell)+Vector2(0.5,0.5))*board._cell_size()
func click(position: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=position
		event.global_position=position
		event.button_index=button
		event.pressed=down
		root.push_input(event,true)
		await process_frame
func run() -> void:
	root.size=Vector2i(1440,900)
	var editor=load("res://tools/pve/scenes/pve_editor.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	await process_frame
	var level: Dictionary=Level.default_level()
	check(editor.load_document(level).is_empty(),"editor loads valid document")
	var before: Dictionary=editor.get_document()
	var invalid:=before.duplicate(true)
	invalid.map.width="bad"
	check(not editor.load_document(invalid).is_empty() and editor.get_document()==before,"invalid editor document preserves draft")
	var board=editor.get("_board")
	await click(cell_screen(board,Vector2i(3,2)))
	check(editor.get_document().map.deployment[2][3]=="1","viewport input paints allowed deployment cell")
	await click(cell_screen(board,Vector2i(3,2)),MOUSE_BUTTON_RIGHT)
	check(editor.get_document().map.deployment[2][3]=="0","viewport right input paints forbidden cell")
	editor._on_add_spawn()
	check(editor.get_document().spawns.size()==2,"editor adds spawn record")
	var record: Dictionary=editor.get("_doc").spawns[0]
	editor._on_duplicate_spawn(record)
	check(editor.get_document().spawns.size()==3,"editor duplicates spawn record")
	var ids: Dictionary={}
	for item in editor.get_document().spawns: ids[item.id]=true
	check(ids.size()==3,"duplicated records have unique IDs")
	editor._on_sort_spawns()
	check(Level.validate(editor.get_document()).is_empty(),"editing operations preserve valid spawn data")
	var path:="res://.local/artifacts/pve-tools-level.json"
	check(editor.try_save(path).is_empty(),"editor saves valid JSON")
	var loaded: Dictionary=Level.load_level(path)
	check(loaded.errors.is_empty() and loaded.level==editor.get_document(),"saved editor JSON round-trips without loss")
	var saved_text:=FileAccess.get_file_as_string(path)
	before=editor.get_document()
	check(not editor.open_path("res://.local/artifacts/not-a-level.json").is_empty() and editor.get_document()==before,"failed open preserves draft")
	editor._on_clear_deployment()
	check(not editor.try_save(path).is_empty() and FileAccess.get_file_as_string(path)==saved_text,"invalid save preserves existing file bytes")
	var precise_level:=level.duplicate(true)
	precise_level.enemy_templates.grunt.stats.hp=12.345
	check(editor.load_document(precise_level).is_empty(),"editor accepts precise source parameters")
	check(editor.try_save("res://.local/artifacts/pve-tools-precision.json").is_empty(),"untouched precise parameters can be saved")
	check(Level.load_level("res://.local/artifacts/pve-tools-precision.json").level.enemy_templates.grunt.stats.hp==precise_level.enemy_templates.grunt.stats.hp,"untouched SpinBox display never rounds source JSON precision")
	var max_seed_level:=level.duplicate(true)
	max_seed_level.rules.default_seed=9007199254740991
	check(editor.load_document(max_seed_level).is_empty(),"editor accepts maximum portable seed")
	check(editor.try_save("res://.local/artifacts/pve-tools-max-seed.json").is_empty(),"editor form round trip preserves maximum seed")
	check(Level.load_level("res://.local/artifacts/pve-tools-max-seed.json").level.get("rules",{}).get("default_seed",0)==9007199254740991,"saved editor seed is exact")
	editor.load_document(level)
	editor.get("_name_edit").text = "未保存的试运行草稿"
	editor.get("_name_edit").text_changed.emit("未保存的试运行草稿")
	check(editor.get_document().name=="未保存的试运行草稿","text field edits update current draft")
	editor._on_window_close_requested()
	check(editor._dialog_open(),"closing dirty editor requests discard confirmation")
	editor.get("_dialogs").back().canceled.emit()
	await process_frame
	check(editor.get_document().name=="未保存的试运行草稿","canceling close preserves unsaved editor draft")
	editor._set_status("未保存草稿，可一键预览或保存。",Color("6dd36d"))
	await process_frame
	await capture("res://.local/artifacts/pve_editor.png")
	editor._on_preview_pressed()
	await process_frame
	await process_frame
	var preview=editor.get("_tester")
	check(preview!=null and not editor.get("_root").visible,"editor preview opens separate tester and hides editor")
	if preview!=null:
		check(preview.get_level().name=="未保存的试运行草稿","preview uses unsaved document without disk write")
		preview.back_requested.emit()
		await process_frame
		check(editor.get("_root").visible and editor.get_document().name=="未保存的试运行草稿","return from preview retains unsaved edits")
	editor.queue_free()
	await process_frame
	var tester=load("res://tools/pve/scenes/pve_tester.tscn").instantiate()
	root.add_child(tester)
	await process_frame
	await process_frame
	tester.set_process(false)
	check(tester.set_level(level).is_empty() and tester.current_placements().is_empty(),"tester loads read-only level with empty player lineup")
	check(tester.current_seed()==level.rules.default_seed,"tester defaults to level seed")
	check(tester._commit_seed_text("9007199254740991") and tester.current_seed()==9007199254740991,"tester accepts maximum positive seed exactly")
	check(tester._commit_seed_text("-9007199254740991") and tester.current_seed()==-9007199254740991,"tester accepts maximum negative seed exactly")
	check(not tester._commit_seed_text("9007199254740992"),"tester rejects seed beyond portable range")
	tester._commit_seed_text(str(level.rules.default_seed))
	before=tester.get_level()
	check(not tester.set_level(invalid).is_empty() and tester.get_level()==before,"tester rejects malformed level without replacement")
	check(not tester.place_unit("warrior",Vector2i(4,3)).is_empty(),"tester refuses forbidden cell")
	board=tester.get("_board")
	await click(cell_screen(board,Vector2i(0,2)))
	check(tester.current_placements().size()==1,"viewport input deploys player")
	await click(cell_screen(board,Vector2i(0,2)),MOUSE_BUTTON_RIGHT)
	check(tester.current_placements().is_empty(),"viewport input deletes player")
	tester.get("_sample_roster_button").pressed.emit()
	var lineup: Array=tester.current_placements()
	check(lineup.size()==4 and Level.validate_roster(level,lineup).is_empty(),"sample lineup respects player rules")
	var roster_path:="res://.local/artifacts/pve-tools-roster.json"
	check(tester.save_roster_path(roster_path).is_empty(),"tester saves separate roster JSON")
	check(tester.load_roster_path(roster_path).is_empty() and tester.current_placements()==lineup,"tester restores roster IDs and positions")
	await capture("res://.local/artifacts/pve_tester_setup.png")
	tester.get("_start_button").pressed.emit()
	check(tester.current_phase()=="running","tester starts PvE model")
	check(not tester.place_unit("mage",Vector2i(1,2)).is_empty(),"running deployment is locked")
	check(not tester.set_level(level).is_empty() and tester.current_placements()==lineup,"running level replacement is locked")
	check(not tester.load_roster_path(roster_path).is_empty(),"running roster file callback is locked")
	tester.get("_pause_button").pressed.emit()
	var sim=tester.get("_sim")
	var tick: int=sim.snapshot().tick
	tester._process(1.0)
	check(sim.snapshot().tick==tick,"paused time does not advance simulation")
	tester.get("_step_button").pressed.emit()
	check(sim.snapshot().tick==tick+1,"single step advances exactly one simulation step")
	check(not tester.get("_seed_edit").editable and not board.editable,"pause locks seed and board")
	tester.get("_pause_button").pressed.emit()
	var guard:=0
	while tester.current_phase()=="running" and guard<15000:
		tester._process(1.0/60.0)
		guard+=1
	check(guard<15000 and tester.current_snapshot().result=="victory","default sample lineup completes PvE level")
	check(not tester.is_result_visible(),"result is not shown immediately when model finishes")
	var final: Dictionary=sim.snapshot()
	tester._process(0.49)
	check(not tester.is_result_visible() and sim.snapshot()==final,"scene frozen during first0.49 real seconds")
	tester._process(0.02)
	check(tester.is_result_visible(),"result appears after0.5 real seconds")
	await capture("res://.local/artifacts/pve_tester_result.png")
	tester.get("_reset_button").pressed.emit()
	check(tester.current_phase()=="prep" and tester.current_placements()==lineup,"reset restores prebattle roster")
	check(tester.current_seed()==level.rules.default_seed,"reset preserves actual battle seed")
	var final_results: Array=[]
	for speed_index in range(3):
		tester.get("_speed_option").selected=speed_index
		tester._on_speed_selected(speed_index)
		tester.get("_start_button").pressed.emit()
		guard=0
		while tester.current_phase()=="running" and guard<16000:
			tester._process(1.0/60.0)
			guard+=1
		final_results.append(tester.current_snapshot())
		tester.get("_reset_button").pressed.emit()
	check(final_results[0]==final_results[1] and final_results[1]==final_results[2],"0.5/1/2 playback produces identical PvE final snapshots")
	check(tester.get_level()==before,"testing and roster save never mutate level document")
	var timeout_level:=level.duplicate(true)
	timeout_level.rules.timeout=0.05
	timeout_level.spawns[0].time=0.0
	timeout_level.enemy_templates.grunt.stats.damage=10000.0
	timeout_level.enemy_templates.grunt.stats.range=20.0
	timeout_level.enemy_templates.grunt.stats.hp=10000.0
	tester.set_level(timeout_level)
	tester.place_unit("warrior",Vector2i(0,2))
	tester.get("_start_button").pressed.emit()
	for i in range(10): tester._process(1.0/60.0)
	check(tester.current_snapshot().reason=="timeout" and not tester._players_text().contains("秒后复活"),"timeout result never promises a revival that cannot happen")
	tester._process(0.51)
	await capture("res://.local/artifacts/pve_tester_timeout.png")
	tester.queue_free()
	await process_frame
	print("PVE TOOLS RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
