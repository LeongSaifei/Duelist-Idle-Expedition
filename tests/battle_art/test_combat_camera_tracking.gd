extends SceneTree

const Layer := preload("res://scripts/views/expedition/battle/expedition_battle_layer.gd")
const Examples := preload("res://scripts/battle_art/board_art_examples.gd")

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func run() -> void:
	root.size = Vector2i(1120,700)
	root.content_scale_size = root.size
	var layer := Layer.new()
	root.add_child(layer)
	var battle := layer.battle_view
	var ally := {"id":"a","visual":"Humans/Knight/Bulwark","team":"red","hp":100,"max_hp":100,"position":Vector2(.75,1.3)}
	var enemy := {"id":"b","visual":"Monsters/Undead/DreadKnight","team":"blue","hp":100,"max_hp":100,"position":Vector2(9.4,6.7)}
	var state := {"map":Examples.expedition_map("pass").map,"phase":"combat","units":[ally,enemy],"wave":0,"waves":2}
	layer.set_snapshot(state)
	battle.set_process(false)
	for step in 90:
		battle._process(1.0/60.0)
	var original: float = battle.view_zoom
	var original_pan: Vector2 = battle.view_pan
	ally.position = Vector2(3.6,3.1)
	enemy.position = Vector2(5.2,4.0)
	layer.set_snapshot(state)
	battle.set_process(false)
	battle._process(1.0/60.0)
	var early: float = battle.view_zoom
	for step in 90:
		battle._process(1.0/60.0)
	check(early < battle.view_zoom and original < battle.view_zoom, "close engagement eases into a tighter frame")
	check(not battle.view_pan.is_equal_approx(original_pan), "composition adapts to both actors")
	ally.position = Vector2(.6,1.1)
	enemy.position = Vector2(9.3,6.4)
	layer.set_snapshot(state)
	battle.set_process(false)
	for step in 100:
		battle._process(1.0/60.0)
	check(_all_visible(battle), "distant actors and overhead silhouettes fit inside the composition")
	battle.set_pinned_unit("a")
	check(battle._follow_unit_id == "a", "selecting on the board enables follow")
	for step in 90:
		battle._process(1.0/60.0)
	var followed_pan: Vector2 = battle.view_pan
	ally.position += Vector2(1.8,1.9)
	layer.set_snapshot(state)
	battle.set_process(false)
	for step in 100:
		battle._process(1.0/60.0)
	check(battle._follow_unit_id == "a" and not battle.view_pan.is_equal_approx(followed_pan), "camera tracks the chosen actor during movement")
	check(_all_visible(battle), "following retains the rest of the battlefield")
	ally.hp = 0
	layer.set_snapshot(state)
	battle.set_process(false)
	battle._process(1.0/60.0)
	check(battle._follow_unit_id.is_empty(), "death returns to group framing")
	battle.pan_by(Vector2(75,15))
	var manual: Vector2 = battle.view_pan
	battle._process(.5)
	check(battle.view_pan == manual, "manual movement overrides automatic framing")
	for step in 60:
		battle._process(1.0 / 60.0)
	check(battle.is_camera_offset(), "automatic framing waits while manual control is recent")
	for step in 180:
		battle._process(1.0 / 60.0)
	check(not battle.is_camera_offset(), "automatic framing resumes after four seconds without input")
	battle.pan_by(Vector2(12, 4))
	battle.reset_camera()
	check(not battle.is_camera_offset(), "reset re-enables automatic framing immediately")
	layer._wake_side_hud()
	await process_frame
	# The test controls the timer directly and keeps the pointer clear of both cards.
	root.warp_mouse(Vector2(550,220))
	await process_frame
	layer._dim_side_hud()
	var tween: Tween = layer.get_meta(&"_ui_tween_ally_dim_tween") as Tween if layer.has_meta(&"_ui_tween_ally_dim_tween") else null
	check(tween != null, "idle live combat dims the side HUD")
	if tween != null:
		tween.pause()
		tween.custom_step(.32)
		check(layer.ally_strip.modulate.a < .7 and layer.inspect_dock.modulate.a < .7, "only side panels fade")
	layer._input(InputEventMouseMotion.new())
	check(layer.ally_strip.modulate.a == 1.0 and layer.inspect_dock.modulate.a == 1.0, "pointer movement restores original opacity")
	layer.set_motion_enabled(false)
	layer._dim_side_hud()
	var reduced_tw: Tween = layer.get_meta(&"_ui_tween_ally_dim_tween") as Tween if layer.has_meta(&"_ui_tween_ally_dim_tween") else null
	check((reduced_tw == null or not reduced_tw.is_running()) and layer.ally_strip.modulate.a == 1.0, "reduced motion keeps panels fully readable")
	layer.clear()
	layer.queue_free()
	await process_frame
	print("COMBAT_CAMERA_TRACKING_RESULT failures=",failures)
	quit(int(failures > 0))

func _all_visible(battle: Control) -> bool:
	var board: Rect2 = battle._board_rect()
	var cell := board.size.x / float(battle._cols)
	var hull: Rect2 = battle._camera_hull(board)
	var fit := Rect2(board.position+hull.position*cell,hull.size*cell)
	return Rect2(Vector2.ZERO,battle.size).encloses(fit)
