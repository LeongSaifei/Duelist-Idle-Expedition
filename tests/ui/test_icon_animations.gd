extends RefCounted
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Icons = preload("res://scripts/views/shared/icons/ui_icons.gd")
const IconSurface = preload("res://scripts/views/shared/icons/icon_surface.gd")
const Player = preload("res://scripts/views/shared/icons/icon_animation_player.gd")
const Motion = preload("res://scripts/views/shared/rendering/ui_motion.gd")
const Dock = preload("res://scenes/camp/camp_dock.tscn")

func run(tree: SceneTree, check: Callable) -> void:
	var bank := Player.BANK
	var descriptions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/icons/_generated/frames/manifest.json"))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/icons/_generated/source/catalog.json")).icons
	var animated_keys := descriptions.keys().filter(func(key): return not str(descriptions[key].get("kind", "")).begins_with("static_"))
	check.call(bank.get_animation_names().size() == animated_keys.size() and animated_keys.all(func(key): return bank.has_animation(key)), "all registered hover atlases play through the shared bank")
	var svg_keys := animated_keys.filter(func(key): return descriptions[key].has("gesture") and str(catalog[key].source).ends_with(".svg"))
	var gestures := {}
	for key in svg_keys:
		var count := bank.get_frame_count(key)
		var first: AtlasTexture = bank.get_frame_texture(key, 0)
		var image := first.atlas.get_image()
		var neutral := image.get_region(Rect2i(first.region))
		var original := Image.new()
		original.load_svg_from_string(FileAccess.get_file_as_string("res://assets/icons/" + str(catalog[key].source)),2.0)
		original.convert(Image.FORMAT_RGBA8)
		var last: AtlasTexture = bank.get_frame_texture(key, count - 1)
		var variants := {}
		var valid_regions := true
		var clear_edges := true
		for index in count:
			var frame: AtlasTexture = bank.get_frame_texture(key, index)
			valid_regions = valid_regions and frame.region.size == Vector2(48, 48) and Rect2(Vector2.ZERO, image.get_size()).encloses(frame.region)
			variants[hash(image.get_region(Rect2i(frame.region)).get_data())] = true
			# A valid atlas rectangle can still contain a clipped drawing. Inspect
			# its perimeter, where moving blades and rotating arrows used to hit.
			var origin := Vector2i(frame.region.position)
			for edge in 48:
				for point in [Vector2i(edge,0),Vector2i(edge,47),Vector2i(0,edge),Vector2i(47,edge)]:
					clear_edges = clear_edges and image.get_pixelv(origin + point).a <= 0.08
		check.call(count == 16 and not bank.get_animation_loop(key) and valid_regions and variants.size() >= 4, "icon has a real bounded one-shot sequence with changing pixels: " + key)
		check.call(clear_edges, "icon artwork stays inside its transparent frame throughout the gesture: " + key)
		check.call(neutral.get_data() == original.get_data() and image.get_region(Rect2i(last.region)).get_data() == original.get_data(), "icon starts and ends on its exact original transparent artwork: " + key)
		gestures[descriptions[key].gesture] = true
	check.call(gestures.size() == svg_keys.size(), "all registered icons document distinct semantic gestures")
	var standard := [12, 14, 16, 18, 20, 22, 24]
	var all_sizes := Icons.Sizes.GENERAL_SIZES == standard
	for key in Icons.Sizes.ROWS:
		for extent in standard:
			var sized := Icons.texture_at(key, extent)
			all_sizes = all_sizes and sized != null and sized.get_size() == Vector2.ONE * extent
	check.call(all_sizes and not Icons.supports_size("resources/gold", 13), "every general icon has all seven exact grids and rejects undeclared sizes")
	for extent in standard:
		var sized_frames := Player.make_frames("save", &"dark", extent)
		var neutral := Icons.texture_at("save", extent, &"dark_ivory")
		check.call(sized_frames.size() == 16 and sized_frames.front() == neutral and sized_frames.back() == neutral
			and sized_frames[4].get_size() == Vector2.ONE * extent, "size-specific hover frames share the neutral dark artwork at %d px" % extent)
	check.call(Icons.texture_at("items/coin", 36).get_size() == Vector2(36, 36)
		and Icons.team_banner(1, 32).get_size() == Vector2(32, 32)
		and Icons.text_source_size("controls/back", 12) == 12
		and Icons.text_source_size("controls/back", 13) == 14
		and Icons.text_texture("controls/back", 13).get_size() == Vector2(13, 13),
		"font-sized icons use exact art or register a nearest-grid rendition")
	for extent in [16, 20, 22, 26, 32]:
		for team in [0, 1]:
			var active := Icons.team_banner(team, extent)
			var inactive := Icons.team_banner(team, extent, false)
			check.call(active == Icons.texture_at("expedition/team_banner_%d" % team, extent)
				and active.get_size() == Vector2.ONE * extent and inactive.get_size() == active.get_size()
				and active.get_image().get_data() != inactive.get_image().get_data(),
				"the same team ID supplies both flag states at %d px" % extent)
	var stamp := Icons.texture_at("almanac/occasions:hanami", 14, &"light", &"unseen")
	check.call(stamp is AtlasTexture and stamp.get_size() == Vector2(14, 14)
		and stamp.get_image().get_used_rect().has_area()
		and Icons.supports_size("almanac/occasions:hanami", 24, &"unseen")
		and Icons.supports_size("expedition/region_crest_0", 18),
		"the small stamp retains its faded mark and both native sizes are registered")
	for extent in [10, 12, 13]:
		check.call(Icons.moon_phase(0.5, extent).get_size() == Vector2.ONE * extent
			and Icons.moon_phase(0.0, extent, true).get_size() == Vector2.ONE * extent,
			"moon phase provider draws the registered grid at %d px" % extent)
	for extent in [12, 14]:
		check.call(Icons.teru_bozu("sunny", extent).get_size() == Vector2.ONE * extent
			and Icons.teru_bozu("rainy", extent).get_size() == Vector2.ONE * extent
			and Icons.teru_bozu("", extent).get_size() == Vector2.ONE * extent,
			"all three prayer variants use the registered %d px grid" % extent)
	check.call(not Icons.supports_size("almanac/moon_phase_0", 14)
		and not Icons.supports_size("almanac/teru_bozu_0", 16)
		and not Icons.supports_size("expedition/team_banner_0", 25),
		"target-grid providers reject undeclared sizes")
	var camp_page := preload("res://scenes/ui/pages/camp_page.tscn").instantiate()
	check.call(Player.symbol_for(camp_page.get_node("Drawer/Body/ExpansionScroll/Expansion/Capacity/Training/Body/Icon").texture) == "training" and Player.symbol_for(camp_page.get_node("Drawer/Body/ExpansionScroll/Expansion/Capacity/Jobs/Body/Icon").texture) == "classes", "capacity indicators distinguish training and professions from attack and the encyclopedia")
	check.call(Player.symbol_for(camp_page.get_node("Drawer/Body/StorePanel/TopBar/ShowOfflineButton").icon) == "history", "the offline record action uses a ledger rather than the loot glyph")
	camp_page.free()
	var portrait := preload("res://scenes/ui/components/character_portrait.tscn").instantiate()
	check.call(Player.symbol_for(portrait.get_node("Content/ActionRow/Replay").icon) == "replay", "animation replay does not borrow the saved-game restore symbol")
	portrait.free()
	var settings := preload("res://scenes/ui/pages/settings_page.tscn").instantiate()
	var page := "Main/Body/Pages/Display/Content/"
	check.call(Player.symbol_for(settings.get_node(page + "Pinned/Icon").texture) == "pin" and Player.symbol_for(settings.get_node(page + "Motion/Icon").texture) == "motion", "window pinning and reduced motion have distinct symbols from dragging and playback pause")
	check.call(Player.symbol_for(settings.get_node("Main/Body/Pages/Developer/Content/TestActions/EconomyLog").icon) == "folder", "opening a log directory uses a folder rather than a multiplayer-room sign")
	settings.free()
	for key in UI.ICONS:
		var concrete := Player.make_frames(key)
		var valid := true
		for frame in concrete:
			var pixels := frame.get_image()
			valid = valid and not frame is AnimatedTexture and not frame is AtlasTexture and pixels.detect_alpha() and pixels.get_used_rect().has_area() and pixels.get_size() == Vector2i(48, 48)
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
	b.text = "保存"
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
	facility.get_node("Plaque/Content/Icon").texture = UI.icon("book")
	host.add_child(facility)
	var motion := Motion.new()
	host.add_child(motion)
	motion.configure(host, func(): return true)
	var pa = a.get_meta("ui_icon_player")
	var pb = b.get_meta("ui_icon_player")
	check.call(pa != pb and pa.frames.is_empty() and pb.frames.is_empty() and a.icon == b.icon and not a.icon is AnimatedTexture, "each button owns its playback clock and starts with shared neutral artwork")
	var button_size := a.get_theme_font_size("font_size")
	check.call(pa.texture.get_size() == Vector2.ONE * button_size and a.icon.get_image().get_size() == Vector2i.ONE * button_size
		and a.icon == Icons.text_texture("save", button_size), "horizontal button frames match the caption's logical grid")
	check.call(resource.has_meta("ui_icon_player") and search.has_meta("ui_icon_player") and not facility.plaque_icon is AnimatedTexture and facility.get_node("Plaque/Content/Icon").texture == facility.plaque_icon, "resource icons, search fields and transparent building plaques receive their own animations")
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
	check.call(pa.symbol == "play" and a.icon == Icons.text_texture("play", button_size) and pa.frames.is_empty(), "changing an action updates its matching animated symbol")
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
	# Drain any accumulated wall-clock delta from the synchronous pixel validation loop before timing playback.
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	pb.play()
	await tree.create_timer(0.16).timeout
	check.call(pb.playing and pb.current_frame > 0 and b.icon == pb.frames[pb.current_frame] and Player.symbol_for(b.icon) == "save", "real elapsed playback displays a concrete frame with its semantic identity")
	await tree.create_timer(pb.duration + 0.05).timeout
	check.call(not pb.playing and b.icon == Icons.text_texture("save", b.get_theme_font_size("font_size")), "one-shot playback finishes on the exact neutral artwork")

	# Dual-surface runtime adaptation contract (single-source light/dark parity + zero disk duplication)
	check.call(IconSurface.resolve_surface("settings", &"dark") == &"dark_ivory" and IconSurface.resolve_surface("eye", &"dark") == &"dark_ivory" and IconSurface.resolve_surface("retreat", &"dark") == &"dark_ivory", "system/control glyphs auto-route to warm-ivory maki-e ramp on dark surfaces")
	check.call(IconSurface.resolve_surface("coin", &"dark") == &"dark_color" and IconSurface.resolve_surface("book", &"dark") == &"dark_color" and IconSurface.resolve_surface("start", &"dark") == &"dark_color" and IconSurface.resolve_surface("monster", &"dark") == &"dark_color", "concrete mineral objects auto-route to lifted dark_color with micro-backlight on dark surfaces")
	var all_dark_valid := true
	var all_dark_edges_clear := true
	for key in UI.ICONS:
		var dark_tex := UI.icon(key, &"dark")
		var img := dark_tex.get_image()
		var resolved := IconSurface.resolve_surface(key, &"dark")
		all_dark_valid = all_dark_valid and dark_tex != UI.icon(key) and img.get_size() == Vector2i(48, 48) and img.get_used_rect().has_area() and Icons.symbol_of(dark_tex) == key and dark_tex.get_meta("icon_surface") == resolved
		for edge in 48:
			for pt in [Vector2i(edge, 0), Vector2i(edge, 47), Vector2i(0, edge), Vector2i(47, edge)]:
				all_dark_edges_clear = all_dark_edges_clear and img.get_pixelv(pt).a <= 0.08
	check.call(all_dark_valid, "every UI icon derives a cached 48x48 dark-surface texture preserving samurai_symbol and icon_surface metadata")
	check.call(all_dark_edges_clear, "dark-surface micro-backlight and ivory shadows strictly respect the outer transparent perimeter")
	var dark_frames := Player.make_frames("settings", &"dark")
	check.call(dark_frames.size() == 16 and dark_frames[0] == UI.icon("settings", &"dark") and dark_frames[15] == UI.icon("settings", &"dark") and Player.symbol_for(dark_frames[5]) == "settings" and dark_frames[5].get_meta("icon_surface") == &"dark_ivory", "dark-surface 16-frame animations share neutral frames and preserve symbol/surface metadata across every frame")
	var dark_btn := Button.new()
	dark_btn.text = "设置"
	UI.button_icon(dark_btn, "settings", 16)
	host.add_child(dark_btn)
	await tree.process_frame
	UI.set_icon_surface(dark_btn, &"dark")
	var dark_player = dark_btn.get_meta("ui_icon_player")
	var dark_size := dark_btn.get_theme_font_size("font_size")
	check.call(dark_player.surface == &"dark_ivory" and dark_btn.icon == Icons.text_texture("settings", dark_size, &"dark_ivory") and dark_btn.get_theme_color("icon_normal_color") == Color.WHITE, "switching a mounted control to dark surface updates its animated player and clears multiplicative darkening tints")
	UI.set_icon_surface(dark_btn, &"light")
	check.call(dark_player.surface == &"light" and dark_btn.icon == Icons.text_texture("settings", dark_size), "switching a control back to light surface restores original warm-washi textures cleanly")
	dark_btn.add_theme_font_size_override("font_size", 15)
	UI.Icons.sync_button_font_size(dark_btn)
	var font_frames := Player.make_frames("settings", &"light", 15, true)
	check.call(dark_btn.icon.get_size() == Vector2(15, 15) and dark_player.size_px == 15
		and font_frames.all(func(frame): return frame.get_size() == Vector2(15, 15)),
		"font change resizes the button and its complete hover clip to the registered text grid")

	host.free()
	Engine.max_fps = previous_fps
