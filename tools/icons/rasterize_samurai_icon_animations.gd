extends SceneTree
## Compile the authored SVG parts to transparent, compact 4x4 frame atlases.
func _initialize() -> void:
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://.local/artifacts/icon-animation-build.json"))
	for job in jobs:
		var atlas := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		atlas.fill(Color.TRANSPARENT)
		for index in job.frames.size():
			var frame := Image.new()
			var error := frame.load_svg_from_string(job.frames[index])
			if error != OK:
				push_error("SVG frame failed: %s / %d" % [job.key, index])
				quit(1)
				return
			frame.convert(Image.FORMAT_RGBA8)
			atlas.blit_rect(frame, Rect2i(0, 0, 24, 24), Vector2i(index % 4 * 24, index / 4 * 24))
		var error := atlas.save_png("res://assets/ui/icons/frames/%s.png" % job.key)
		if error != OK:
			quit(error)
			return
	print("Compiled ", jobs.size(), " icon atlases")
	quit()
