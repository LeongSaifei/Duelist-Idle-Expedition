extends SceneTree
## Export one authored SpriteFrames clip to the editor's temporary directory.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		quit(1)
		return
	var frames := preload("res://scripts/views/shared/characters/character_library.gd").new(true).frames(args[0])
	var clip := StringName(args[1])
	if frames == null or not frames.has_animation(clip):
		quit(1)
		return
	var images: Array[Image] = []
	var durations: Array[float] = []
	var bounds := Rect2i()
	for i in frames.get_frame_count(clip):
		var texture := frames.get_frame_texture(clip, i)
		var image := texture.get_image()
		if image == null or image.is_empty():
			quit(1)
			return
		image.convert(Image.FORMAT_RGBA8)
		images.append(image)
		var visible := image.get_used_rect()
		if visible.has_area():
			bounds = bounds.merge(visible) if bounds.has_area() else visible
		durations.append(frames.get_frame_duration(clip, i) / frames.get_animation_speed(clip))
	if images.is_empty() or not bounds.has_area():
		quit(1)
		return
	var size := bounds.size
	var sheet := Image.create_empty(size.x * images.size(), size.y, false, Image.FORMAT_RGBA8)
	for i in images.size():
		var src := images[i]
		var rect := bounds.intersection(Rect2i(Vector2i.ZERO, src.get_size()))
		if rect.has_area():
			sheet.blit_rect(src, rect, Vector2i(size.x * i, 0) + rect.position - bounds.position)
	if sheet.save_png(args[2].path_join("clip.png")) != OK:
		quit(1)
		return
	print(JSON.stringify({"width":size.x,"height":size.y,"durations":durations,"loop":frames.get_animation_loop(clip)}))
	quit(0)
