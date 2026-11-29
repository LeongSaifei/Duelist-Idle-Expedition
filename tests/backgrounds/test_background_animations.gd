extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var dock := preload("res://scenes/camp/camp_dock.tscn").instantiate()
	root.add_child(dock)
	dock.set_motion_enabled(false)
	var props := {}
	for node in dock.foreground_scenery.get_children():
		if node.has_meta("decoration"):
			var animation: AnimatedTexture = node.texture
			if animation == null or not animation.pause or animation.current_frame != 0 or node.material.get_shader_parameter("ground_decoration") != true:
				push_error("FAIL: reduced motion or weather material on " + str(node.name))
				quit(1)
				return
			props[node.get_meta("decoration")] = true
	dock._update_wind(1.0)
	dock.set_motion_enabled(true)
	var grass := dock.get_node("ForegroundScenery/Grass02") as TextureRect
	var other := dock.get_node("ForegroundScenery/Grass06") as TextureRect
	var ok: bool = props.size() == 4 and not grass.texture.pause and grass.texture != other.texture
	dock.foreground_scenery.hide()
	ok = ok and grass.texture.pause
	dock.foreground_scenery.show()
	ok = ok and not grass.texture.pause
	dock.set_motion_enabled(false)
	dock.foreground_scenery.hide()
	dock.foreground_scenery.show()
	ok = ok and grass.texture.pause
	dock.free()
	print("BACKGROUND_ANIMATION_TEST_COMPLETE props=", props.size(), " motion=", ok)
	quit(0 if ok else 1)
