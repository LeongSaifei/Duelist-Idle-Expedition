extends RefCounted
const UI = preload("res://scripts/views/ui_theme.gd")
const Player = preload("res://scripts/views/icon_animation_player.gd")
const Motion = preload("res://scripts/views/ui_motion.gd")
const Dock = preload("res://scenes/camp/camp_dock.tscn")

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
	for key in UI.ICONS:
		var concrete := Player.make_frames(key)
		var valid := true
		for frame in concrete:
			var pixels := frame.get_image()
			valid = valid and not frame is AnimatedTexture and not frame is AtlasTexture and pixels.detect_alpha() and pixels.get_used_rect().has_area() and pixels.get_size() == Vector2i(24, 24)
		check.call(valid, "icon frames have concrete transparent pixels before playback: " + key)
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
	var dock := Dock.instantiate()
	var facility: Button = dock.get_node("Forge")
	dock.remove_child(facility)
	dock.free()
	facility.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	facility.size = Vector2(220, 130)
	facility.get_node("Plaque/Icon").texture = UI.icon("book")
	host.add_child(facility)
	var motion := Motion.new()
	host.add_child(motion)
	motion.configure(host, func(): return true)
	var pa = a.get_meta("ui_icon_player")
	var pb = b.get_meta("ui_icon_player")
	check.call(pa != pb and pa.frames[0] == pb.frames[0] and not a.icon is AnimatedTexture, "each button owns its playback clock while sharing the compiled frame textures")
	check.call(pa.texture.get_size() == Vector2(24, 24) and pa.frames[0].get_image().get_size() == Vector2i(24, 24) and pa.frames[0] == UI.icon("save"), "displayed textures contain individual frames, never the complete atlas sheet")
	check.call(resource.has_meta("ui_icon_player") and search.has_meta("ui_icon_player") and not facility.plaque_icon is AnimatedTexture and facility.get_node("Plaque/Icon").texture == facility.plaque_icon, "resource icons, search fields and transparent building plaques receive their own animations")
	check.call(facility.get_meta("ui_icon_player").symbol == "book", "facility animation uses the editor-authored plaque texture instead of a hardcoded symbol")
	var plaque: Panel = facility.get_node("Plaque")
	plaque.position += Vector2(8, -3)
	var effect: Node2D = motion._effect(facility)
	check.call(effect.target_rect().is_equal_approx(plaque.get_rect().grow(-2)), "interaction highlight follows a manually moved native plaque")
	var minimum := a.custom_minimum_size
	var actions := [0]
	a.pressed.connect(func(): actions[0] += 1)
	motion._press(a)
	a.pressed.emit()
	pa._show_frame(5)
	check.call(actions[0] == 1 and pa.playing and not pb.playing and pb.current_frame == 0, "icon playback never delays the action or starts another button's matching icon")
	UI.button_icon(a, "save")
	check.call(a.icon == pa.texture and pa.current_frame == 5, "ordinary UI refresh preserves the currently playing icon")
	pa.hover_to(false)
	check.call(not pa.playing and pa.current_frame == 0, "leaving an icon restores the exact neutral frame")
	UI.button_icon(a, "play")
	check.call(pa.symbol == "play" and pa.frames[0] == UI.icon("play") and pa.frames.size() == 16, "changing an action updates its matching animated symbol")
	a.disabled = true
	check.call(not pa.play() and not pa.playing, "disabled actions cannot start their icon animation")
	a.disabled = false
	motion._press(a)
	motion.set_enabled(false)
	check.call(not pa.playing and pa.current_frame == 0 and not resource.get_meta("ui_icon_player").playing, "reduce motion immediately freezes every icon on its neutral artwork")
	check.call(a.custom_minimum_size == minimum and facility.get_theme_stylebox("normal") is StyleBoxEmpty, "animated frames preserve text spacing, hit areas and transparent camp buildings")
	motion.set_enabled(true)
	pa.play()
	a.hide()
	check.call(not pa.playing and pa.current_frame == 0, "hidden icons stop native texture playback")
	a.show()
	pa.play()
	a.free()
	check.call(not pa.playing and pa.watched_window == null, "removing an animated control releases its native window watcher")
	await tree.process_frame
	await tree.process_frame
	pb.play()
	await tree.create_timer(0.12).timeout
	check.call(pb.playing and pb.current_frame > 0 and b.icon == pb.frames[pb.current_frame] and Player.symbol_for(b.icon) == "save", "real elapsed playback displays a concrete frame with its semantic identity")
	await tree.create_timer(pb.duration + 0.05).timeout
	check.call(not pb.playing and b.icon == UI.icon("save"), "one-shot playback finishes on the exact neutral artwork")
	host.free()
	Engine.max_fps = previous_fps
