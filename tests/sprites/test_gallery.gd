extends SceneTree
const Library = preload("res://scripts/views/shared/character_library.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func _run() -> void:
	var gallery = load("res://scenes/ui/components/enemy_gallery.tscn").instantiate()
	var host := Control.new()
	host.theme = load("res://assets/ui/game_theme.tres")
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	host.add_child(gallery)
	gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.content_scale_size = Vector2i(760, 440)
	root.size = Vector2i(760, 440)
	await process_frame
	var total := 0
	for category in Library.CATEGORIES:
		gallery.set_category(category)
		await process_frame
		var roles: Array = gallery.library.roles(category)
		total += roles.size()
		check(gallery.count.text == "%d / %d" % [roles.size(), roles.size()], category + " count")
		for role in roles:
			gallery.select(role.id)
			check(not gallery.traits.text.is_empty() and not gallery.skill_name.text.is_empty() and not gallery.skill_description.text.is_empty() and not gallery.advice.text.is_empty() and not gallery.story.text.is_empty(), "complete almanac entry " + str(role.id))
			check(gallery.preview.visual_id == role.id and gallery.preview.actor.sprite_frames != null, "select " + str(role.id))
			if not gallery.signature_play.disabled:
				gallery._demonstrate_signature()
				check(gallery.preview.action == gallery.action_picker.get_selected_metadata() and not str(gallery.preview.action).contains("idle"), "entry demonstration plays an available action " + str(role.id))
			for index in gallery.action_picker.item_count:
				gallery.action_picker.select(index)
				gallery._play_selected()
				var frames: SpriteFrames = gallery.preview.actor.sprite_frames
				var valid := frames != null and frames.has_animation(gallery.preview.action)
				for frame in frames.get_frame_count(gallery.preview.action):
					valid = valid and frames.get_frame_texture(gallery.preview.action, frame) != null
				check(valid, "action " + str(role.id) + " / " + str(gallery.action_picker.get_selected_metadata()))
			gallery.preview.arrange()
			var actor: AnimatedSprite2D = gallery.preview.actor
			var area: Rect2 = gallery.preview.visible_bounds
			var drawn := Rect2(actor.position + (actor.offset + area.position) * actor.scale, area.size * actor.scale)
			check(Rect2(Vector2.ZERO, gallery.preview.size).grow(1).encloses(drawn), "preview fits " + str(role.id))
	check(total == gallery.cards.size(), "all characters included, effects excluded from cards")
	check(Library.CATEGORIES.keys() == ["Humans", "Monsters"], "retired familiar category is absent")
	check(gallery.library.roles("Familiars").is_empty() and gallery.library.frames("Familiars/Wilderness/WarBear") == null, "retired familiars cannot load frames or enter the codex")
	check(not gallery.has_node("Index/Content/Header/Categories/Familiars"), "familiar tab is removed from the scene")
	gallery.set_category("Humans")
	await process_frame
	var paladin = gallery.cards["Humans/Knight/Paladin"].preview
	var iron_fist = gallery.cards["Humans/Monk/IronFist"].preview
	var paladin_density: float = gallery.library.pixel_density(paladin.visual_id)
	var iron_density: float = gallery.library.pixel_density(iron_fist.visual_id)
	check(paladin.actor.scale * paladin_density == iron_fist.actor.scale * iron_density, "legacy and high-density thumbnails share the same logical pixel ruler")
	check(is_equal_approx((paladin.visible_bounds.size.y * paladin.actor.scale.y) / (iron_fist.visible_bounds.size.y * iron_fist.actor.scale.y), (paladin.visible_bounds.size.y / paladin_density) / (iron_fist.visible_bounds.size.y / iron_density)), "thumbnail size ratio matches normalized source pixels, including weapon extents")
	check(paladin.actor.position.y == iron_fist.actor.position.y, "thumbnail feet share the same baseline")
	root.content_scale_size = Vector2i(1120, 556)
	root.size = Vector2i(1120, 556)
	await process_frame
	await process_frame
	gallery.select("Humans/Knight/Paladin")
	check(gallery.preview.size.x > 320 and gallery.preview.actor.scale.x >= 2.0, "wide codex expands center column and enlarges the portrait")
	gallery.set_category("Monsters")
	gallery.search.text = "Banshee"
	gallery._filter(0)
	check(gallery.selected == "Monsters/Undead/Banshee" and gallery.count.text.begins_with("1 /"), "English search")
	gallery._demonstrate_signature()
	check(gallery.preview.action == "attack1", "banshee signature demonstrates the scream instead of the claw strike")
	gallery.search.text = "菌丝"
	gallery._filter(0)
	check(gallery.selected == "Monsters/Swamp/FungalGiant", "Chinese search")
	gallery.search.text = "no-such-character"
	gallery._filter(0)
	check(gallery.empty.visible and not gallery.details.visible and not gallery.info_panel.visible and not gallery.preview.actor.is_playing(), "empty search hides stale information and pauses preview")
	gallery.set_category("Monsters")
	gallery.select("Monsters/Undead/DreadKnight")
	gallery.speed.select(2)
	gallery.speed.item_selected.emit(2)
	check(gallery.preview.actor.speed_scale == 2.0, "speed selector changes animation playback")
	gallery.paused = true
	gallery._sync_motion()
	check(not gallery.preview.actor.is_playing(), "pause")
	gallery.paused = false
	gallery._play_selected()
	check(gallery.preview.actor.is_playing(), "resume")
	gallery.set_motion_enabled(false)
	gallery._play_selected()
	check(not gallery.preview.actor.is_playing(), "reduced motion respected when changing action")
	gallery.set_motion_enabled(true)
	gallery.hide()
	check(not gallery.preview.actor.is_playing(), "closing codex pauses preview")
	gallery.show()
	gallery.set_category("Humans")
	gallery.select("Humans/Ranger/Ballista")
	gallery.set_category("Monsters")
	gallery.set_category("Humans")
	check(gallery.selected == "Humans/Ranger/Ballista", "category restores selection")
	gallery.set_category("Monsters")
	gallery.select("Monsters/Undead/Banshee")
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://.local/artifacts")
		root.get_texture().get_image().save_png("res://.local/artifacts/ui-character-codex.png")
	root.content_scale_size = Vector2i(760, 200)
	root.size = Vector2i(760, 200)
	await process_frame
	await process_frame
	var last = gallery.cards["Monsters/Void/VoidMage"]
	gallery.scroll.ensure_control_visible(last)
	await process_frame
	check(gallery.scroll.get_global_rect().has_point(last.get_global_rect().get_center()), "short-window list keeps card centers reachable by mouse")
	host.queue_free()
	await process_frame
	print("GALLERY: %d checks, %d failures" % [checks, failures])
	quit(failures)
