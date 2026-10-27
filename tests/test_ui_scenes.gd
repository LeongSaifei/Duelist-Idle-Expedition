extends RefCounted
## Guard the editor contract: fixed controls exist before _ready and keep edits.
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const Floating = preload("res://scenes/ui/floating_status.tscn")
const Dock = preload("res://scenes/ui/camp_dock.tscn")
const Game = preload("res://scenes/ui/game_view.tscn")
const Preparation = preload("res://scenes/ui/expedition_preparation.tscn")

func run(tree: SceneTree, check: Callable) -> void:
	var game := Game.instantiate()
	var pages := Bindings.collect(game, "game_page")
	check.call(pages.size() == 5 and not pages.has("forge"), "five management pages with integrated equipment exist in the saved scene before ready")
	check.call(pages.roster.scene_file_path.ends_with("roster_page.tscn") and pages.settings.scene_file_path.ends_with("settings_page.tscn"), "management pages are reusable external scene instances")
	var refs := Bindings.collect(game, "game_ref")
	check.call(refs.roster_grid.get_child_count() == 0 and refs.has("gear_panel") and not refs.has("forge_grid"), "roster owns one card host and an integrated equipment panel")
	game.free()

	var floating := Floating.instantiate()
	var fields := Bindings.collect(floating, "floating_ref")
	fields.expand_button.text = "Editor-authored caption"
	fields.drag_handle.owner = null
	fields.drag_handle.reparent(fields.expand_button.get_parent())
	fields.drag_handle.name = "MovedDragHandle"
	var fixed_count := floating.find_children("*", "Control", true, false).size()
	tree.root.add_child(floating)
	check.call(floating.expand_button.text == "Editor-authored caption", "running a scene preserves editor-authored button text")
	check.call(floating.drag_handle.name == "MovedDragHandle", "semantic bindings survive editor reparenting and renaming")
	check.call(floating.find_children("*", "Control", true, false).size() == fixed_count, "floating panel does not rebuild or duplicate fixed controls at ready")
	var actions := [0]
	floating.expand_requested.connect(func(): actions[0] += 1)
	floating.expand_button.pressed.emit()
	check.call(actions[0] == 1, "scene button forwards one user intention")
	floating.free()

	var dock := Dock.instantiate()
	dock.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var facility: Button = Bindings.collect(dock, "dock_nav").roster
	facility.offset_left += 13.0
	var authored_offset := facility.offset_left
	tree.root.add_child(dock)
	for key in ["roster", "forge", "camp", "pvp"]:
		var entrance: Button = Bindings.collect(dock, "dock_nav")[key]
		var transparent := true
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			transparent = transparent and entrance.get_theme_stylebox(state) is StyleBoxEmpty
		check.call(transparent, "camp building stays transparent in every interaction state: " + key)
	dock.size = Vector2(1200, 200)
	dock.arrange()
	check.call(is_equal_approx(facility.offset_left, authored_offset), "camp resize preserves editor-authored facility anchor offsets")
	check.call(facility.pieces.size() >= 2 and facility.pieces[0][0] is Texture2D, "building artwork is serialized in the scene for Inspector editing")
	dock.free()

	var preparation := Preparation.instantiate()
	tree.root.add_child(preparation)
	check.call(preparation.map_view.get_child_count() == 1, "map empty state is scene-authored and is not duplicated at ready")
	preparation.free()

	# The editor's embedded game window can have arbitrary dimensions.
	# Verify actual engine transforms, allowing one physical pixel of rounding.
	var embedded := tree.root.gui_embed_subwindows
	tree.root.gui_embed_subwindows = false
	for extent in [Vector2i(1990, 405), Vector2i(900, 900), Vector2i(800, 240)]:
		var window := Window.new()
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		window.content_scale_size = Vector2i(1280, 160)
		window.size = extent
		tree.root.add_child(window)
		window.show()
		await tree.process_frame
		await tree.process_frame
		var transform := window.get_final_transform()
		check.call(absf(transform.x.x - transform.y.y) <= 1.0 / 160.0 and transform.origin.y > 0, "nonmatching game window letterboxes without distorting its 8:1 canvas: %s" % extent)
		window.free()
	tree.root.gui_embed_subwindows = embedded
