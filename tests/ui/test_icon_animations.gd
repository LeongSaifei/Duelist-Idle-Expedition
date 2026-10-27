extends RefCounted
const UI = preload("res://scripts/views/ui_theme.gd")
const Player = preload("res://scripts/views/icon_animation_player.gd")
const Motion = preload("res://scripts/views/ui_motion.gd")
const Facility = preload("res://scripts/views/camp_facility.gd")

func run(tree: SceneTree, check: Callable) -> void:
	var bank := Player.BANK
	var descriptions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/icons/frames/manifest.json"))
	check.call(bank.get_animation_names().size() == UI.ICONS.size() and descriptions.size() == UI.ICONS.size(), "every canonical samurai icon has an authored animation and semantic description")
	var gestures := {}
	for key in UI.ICONS:
		var count := bank.get_frame_count(key)
		var first: AtlasTexture = bank.get_frame_texture(key, 0)
		var image := first.atlas.get_image()
		var neutral := image.get_region(Rect2i(first.region))
		var original := Image.new()
		original.load_svg_from_string(FileAccess.get_file_as_string("res://assets/ui/icons/source/%s.svg" % key))
		original.convert(Image.FORMAT_RGBA8)
		var last: AtlasTexture = bank.get_frame_texture(key, count - 1)
		var variants := {}
		var valid_regions := true
		for index in count:
			var frame: AtlasTexture = bank.get_frame_texture(key, index)
			valid_regions = valid_regions and frame.region.size == Vector2(24, 24) and Rect2(Vector2.ZERO, image.get_size()).encloses(frame.region)
			variants[hash(image.get_region(Rect2i(frame.region)).get_data())] = true
		check.call(count == 16 and not bank.get_animation_loop(key) and valid_regions and variants.size() >= 4, "icon has a real bounded one-shot sequence with changing pixels: " + key)
		check.call(neutral.get_data() == original.get_data() and image.get_region(Rect2i(last.region)).get_data() == original.get_data(), "icon starts and ends on its exact original transparent artwork: " + key)
		gestures[descriptions[key].gesture] = true
	check.call(gestures.size() == UI.ICONS.size(), "all 45 icons document distinct semantic gestures")
	var previous_fps := Engine.max_fps
	var host := Control.new()
	host.theme = UI.create()
	tree.root.add_child(host)
	host.size = Vector2(600, 250)
	var a := Button.new()
	a.text = "保存"
	UI.button_icon(a, "save")
	a.custom_minimum_size = Vector2(0, 32)
	a.size = Vector2(120, 32)
	host.add_child(a)
	var b := Button.new()
	UI.button_icon(b, "save")
	host.add_child(b)
	var resource := TextureRect.new()
	resource.texture = UI.icon("coin")
	resource.custom_minimum_size = Vector2(16, 16)
	host.add_child(resource)
	var search := LineEdit.new()
	search.right_icon = UI.icon("search")
	host.add_child(search)
	var facility := Facility.new()
	facility.set_meta("dock_nav", "forge")
	facility.theme_type_variation = "FacilityButton"
	facility.size = Vector2(220, 130)
	host.add_child(facility)
	var motion := Motion.new()
	host.add_child(motion)
	motion.configure(host, func(): return true)
	var pa = a.get_meta("ui_icon_player")
	var pb = b.get_meta("ui_icon_player")
	check.call(a.icon is AnimatedTexture and a.icon != b.icon and pa.texture.get_frame_texture(0) == pb.texture.get_frame_texture(0), "each button owns its playback clock while sharing the compiled frame textures")
	check.call(pa.texture.get_size() == Vector2(24, 24) and pa.texture.get_frame_texture(0).get_image().get_size() == Vector2i(24, 24) and pa.texture.get_frame_texture(0) == UI.icon("save"), "animated proxies contain individual frames, never the complete atlas sheet")
	check.call(resource.has_meta("ui_icon_player") and search.has_meta("ui_icon_player") and facility.plaque_icon is AnimatedTexture, "resource icons, search fields and transparent building plaques receive their own animations")
	var minimum := a.custom_minimum_size
	var actions := [0]
	a.pressed.connect(func(): actions[0] += 1)
	motion._press(a)
	a.pressed.emit()
	pa.texture.current_frame = 5
	check.call(actions[0] == 1 and not pa.texture.pause and pb.texture.pause and pb.texture.current_frame == 0, "icon playback never delays the action or starts another button's matching icon")
	UI.button_icon(a, "save")
	check.call(a.icon == pa.texture and pa.texture.current_frame == 5, "ordinary UI refresh preserves the currently playing icon")
	pa.hover_to(false)
	check.call(pa.texture.pause and pa.texture.current_frame == 0, "leaving an icon restores the exact neutral frame")
	UI.button_icon(a, "play")
	check.call(pa.symbol == "play" and Player.symbol_for(a.icon) == "play" and a.icon.frames == 16, "changing an action updates its matching animated symbol")
	a.disabled = true
	check.call(not pa.play() and pa.texture.pause, "disabled actions cannot start their icon animation")
	a.disabled = false
	motion._press(a)
	motion.set_enabled(false)
	check.call(pa.texture.pause and pa.texture.current_frame == 0 and resource.get_meta("ui_icon_player").texture.pause, "reduce motion immediately freezes every icon on its neutral artwork")
	check.call(a.custom_minimum_size == minimum and facility.get_theme_stylebox("normal") is StyleBoxEmpty, "animated frames preserve text spacing, hit areas and transparent camp buildings")
	motion.set_enabled(true)
	pa.play()
	a.hide()
	check.call(pa.texture.pause and pa.texture.current_frame == 0, "hidden icons stop native texture playback")
	a.show()
	pa.play()
	a.free()
	check.call(pa.texture.pause and pa.watched_window == null, "removing an animated control releases its native window watcher")
	host.free()
	Engine.max_fps = previous_fps
