extends SceneTree
## Compile the authored SVG parts to transparent, compact 4x4 frame atlases.
func _initialize() -> void:
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://.local/artifacts/icon-animation-build.json"))
	for job in jobs:
		var atlas := Image.create(192, 192, false, Image.FORMAT_RGBA8)
		atlas.fill(Color.TRANSPARENT)
		for index in job.frames.size():
			var frame := Image.new()
			var error := frame.load_svg_from_string(job.frames[index],2.0)
			if error != OK:
				push_error("SVG frame failed: %s / %d" % [job.key, index])
				quit(1)
				return
			frame.convert(Image.FORMAT_RGBA8)
			atlas.blit_rect(frame, Rect2i(0, 0, 48, 48), Vector2i(index % 4 * 48, index / 4 * 48))
		DirAccess.make_dir_recursive_absolute(str(job.atlas).get_base_dir())
		var error := atlas.save_png(job.atlas)
		if error != OK:
			quit(error)
			return
	print("Compiled ", jobs.size(), " icon atlases")
	quit()
