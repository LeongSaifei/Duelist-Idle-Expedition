extends SceneTree
## Native first-frame timings from the isolated QA project.

func _initialize() -> void:
	call_deferred("_measure")


func _measure() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var app := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	current_scene = app
	await RenderingServer.frame_post_draw
	var view: Control = app.get_node("GameView")
	var deferred_pages := ["forge", "bag", "pvp", "almanac", "shop", "codex", "achievements"]
	for key in deferred_pages:
		if view.pages.has(key):
			push_error("The camp startup mounted a lazy page: " + key)
			quit(1)
			return
	if ResourceLoader.has_cached("res://assets/icons/_generated/icon_animations.tres"):
		push_error("The first camp frame loaded the complete hover animation bank.")
		quit(1)
		return
	var timings := {"camp_first_frame": Time.get_ticks_msec()}
	var welcome := view.modal.find_child("WelcomeAccount", true, false) as Control
	if welcome != null:
		if not welcome.is_visible_in_tree() or not view.refs.modal_ok.is_visible_in_tree():
			push_error("The first-launch account form must offer an offline start.")
			quit(1)
			return
		view.refs.modal_ok.pressed.emit()
		await process_frame
	for key in deferred_pages:
		var started := Time.get_ticks_msec()
		view._navigate(key)
		await process_frame
		await RenderingServer.frame_post_draw
		if not view.management_window.visible or not view.pages.has(key) or not view.pages[key].visible:
			push_error("The page did not open: " + key)
			quit(1)
			return
		timings[key + "_first_open"] = Time.get_ticks_msec() - started
	print("STARTUP_TIMINGS ", JSON.stringify(timings))
	quit()
