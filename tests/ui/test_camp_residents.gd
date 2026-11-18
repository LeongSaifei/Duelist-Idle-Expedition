extends RefCounted
const Model = preload("res://scripts/models/game_model.gd")
const Library = preload("res://scripts/views/character_library.gd")
const Dock = preload("res://scenes/camp/camp_dock.tscn")

func run(tree: SceneTree, check: Callable) -> void:
	var model := Model.new()
	var before := model.export_state()
	var library := Library.new(true)
	var dock := Dock.instantiate()
	tree.root.add_child(dock)
	dock.size = Vector2(1280, 160)
	dock.arrange()
	var layer = dock.residents
	# Facility lighting changes material state, never building geometry or input.
	var facility: Button = dock.nav.roster
	var art: TextureRect = facility.art_nodes()[0]
	var authored_position := art.position
	var authored_size := art.size
	facility.set_motion_enabled(false)
	facility.grab_focus()
	check.call(facility.hover_amount == 1.0 and art.material.get_shader_parameter("hover_amount") == 1.0, "keyboard focus highlights the whole building even with reduced motion")
	facility.button_down.emit()
	check.call(facility.press_amount == 0.0, "reduced motion suppresses building press animation")
	facility.release_focus()
	facility.set_motion_enabled(true)
	facility.grab_focus()
	await tree.create_timer(0.2).timeout
	check.call(facility.hover_amount > 0.99 and art.position == authored_position and art.size == authored_size, "facility hover settles without shifting art or its hit area")
	facility.button_down.emit()
	check.call(facility.press_amount == 1.0 and dock.nav.camp.press_amount == 0.0, "press feedback lights only the targeted facility")
	facility.set_motion_enabled(false)
	check.call(facility.press_amount == 0.0, "reducing motion immediately cancels an in-flight building flash")
	facility.release_focus()
	preload("res://scripts/views/camp_texture_motion.gd").apply(dock, false)
	check.call(dock.get_node("Atmosphere").material.get_shader_parameter("motion_enabled") == 0.0 and dock.scenery.get_node("Sky").material.get_shader_parameter("motion_enabled") == 0.0, "reduced motion freezes clouds, foliage and drifting particles")
	check.call(dock.foreground_scenery.visible and dock.get_node("Atmosphere").mouse_filter == Control.MOUSE_FILTER_IGNORE, "foreground details remain visible while the atmosphere passes input through")
	preload("res://scripts/views/camp_texture_motion.gd").apply(dock, true)
	facility.set_motion_enabled(true)
	for width in [800, 1280, 1920]:
		dock.size.x = width
		dock.arrange()
		for entry in dock.RESOURCES:
			var label: Label = dock.refs[entry.key]
			var icon: TextureRect = dock.refs[entry.key + "_icon"]
			if not label.visible:continue
			check.call(label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER and is_equal_approx(label.position.y + label.size.y / 2, icon.position.y + icon.size.y / 2), "resource value and icon share their vertical centre: " + entry.key)
	var motion := preload("res://scripts/views/ui_motion.gd").new()
	dock.add_child(motion)
	motion.configure(dock, func(): return false)
	for tab in [dock.refs.home, dock.nav.expedition]:
		tab.grab_focus()
		motion._hover(tab)
		motion._press(tab)
		check.call(not tab.has_meta("ui_motion_effect"), "shaped navigation uses its own polygon highlight without rectangular feedback")
		check.call(tab.get_meta("ui_icon_player").playing, "shaped navigation still animates its icon")
		tab.release_focus()
	layer.present(model.snapshot(), library)
	# Layouts can hide the decorative layer. Exercise its animation contract
	# explicitly enabled rather than depending on the editor's visibility preset.
	if not layer.visible:
		check.call(not layer.is_processing(), "disabled resident layer pauses its ambient processing")
		layer.show()
	check.call(layer.residents.size() == model.state.roster.size(), "camp animates owned members only, not the entire art catalog")
	check.call(layer.mouse_filter == Control.MOUSE_FILTER_IGNORE and layer.get_index() < dock.foreground_scenery.get_index(), "residents pass input through and sit behind foreground plants")
	var resident: Dictionary = layer.residents.knight
	var actor: AnimatedSprite2D = resident.sprite
	check.call(actor.sprite_frames == library.frames("Humans/Knight/Bulwark") and actor.animation == &"idle", "camp uses the real member's existing idle animation")
	check.call(actor.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and actor.is_playing(), "camp member starts playing with nearest filtering")
	var foot: float = layer.position.y + actor.position.y
	check.call(is_equal_approx(foot, dock.scenery.position.y + dock.scenery.ground_level()), "residents share the buildings' ground baseline")
	var relative_scale := -1.0
	for current in layer.residents.values():
		var normalized: float = absf(current.sprite.scale.y) * library.pixel_density(current.visual_id)
		if relative_scale < 0:
			relative_scale = normalized
		check.call(is_equal_approx(normalized, relative_scale), "camp members use one ruler despite different visible bounds: " + current.visual_id)
	var original_fps := actor.sprite_frames.get_animation_speed(&"run")
	var identity := actor.get_instance_id()
	resident.rest = 0.0
	layer._process(0.1)
	check.call(resident.moving and actor.animation == &"run", "resting member changes to its supplied movement animation")
	var x: float = resident.x
	layer._process(0.2)
	check.call(resident.x > x and actor.position.x == roundf(resident.x), "moving feet advance along the path on whole pixels")
	layer.present(model.snapshot(), library)
	check.call(layer.residents.knight.sprite.get_instance_id() == identity and resident.moving and resident.x > x, "resource refreshes do not recreate or restart residents")
	layer._process(5.0)
	check.call(not resident.moving and actor.animation == &"idle", "member stops at its patrol boundary and returns to idle")
	resident.rest = 0.0
	layer._process(0.1)
	check.call(resident.direction < 0 and actor.scale.x < 0, "member faces its return direction rather than sliding backwards")
	check.call(actor.sprite_frames.get_animation_speed(&"run") == original_fps, "camp playback never changes shared character animation speed")
	layer.set_motion_enabled(false)
	check.call(not layer.is_processing() and not actor.is_playing(), "reduce motion pauses the ambient loop and sprite playback")
	layer.set_motion_enabled(true)
	dock.hide()
	check.call(not layer.is_processing() and not actor.is_playing(), "hidden camp pauses residents immediately")
	dock.show()
	check.call(layer.is_processing() and actor.is_playing(), "showing camp resumes its existing residents")
	model.state.roster.append({"id": "mage", "level": 1, "gear": 0})
	layer.present(model.snapshot(), library)
	check.call(layer.residents.has("mage") and layer.residents.size() == 4, "newly recruited member appears without reloading the scene")
	model.state.roster.remove_at(0)
	layer.present(model.snapshot(), library)
	var slots := {}
	for current in layer.residents.values():
		slots[current.slot] = true
	check.call(not layer.residents.has("knight") and slots.size() == layer.residents.size(), "roster changes remove stale actors and allocate separate stations")
	var malformed := model.snapshot()
	malformed.catalog = malformed.catalog.duplicate(true)
	for hero in malformed.catalog:
		hero.visual_id = ""
	layer.present(malformed, library)
	check.call(layer.residents.is_empty() and not layer.is_processing(), "unbound art never substitutes an unrelated character")
	model.restore_state(before)
	layer.present(model.snapshot(), library)
	for width in [800, 1280, 1920]:
		dock.size = Vector2(width, 160)
		dock.arrange()
		var fits := true
		for current in layer.residents.values():
			var bounds: Rect2 = current.bounds
			var sprite: AnimatedSprite2D = current.sprite
			fits = fits and sprite.position.y <= layer.size.y and sprite.position.y - bounds.size.y * absf(sprite.scale.y) >= 0
			fits = fits and sprite.position.x >= 26 and sprite.position.x <= layer.size.x - 26
		check.call(fits, "camp residents remain grounded and visible at width %d" % width)
	check.call(model.export_state() == before, "ambient presentation never changes progression or starts a battle")
	dock.queue_free()
	await tree.process_frame
