extends SceneTree
## Run with Godot --headless --path . --script tools/icons/generate_application_icons.gd
const DEST := "res://assets/ui/icons/source/application/"

func _initialize() -> void:
	var svg := FileAccess.get_file_as_string(DEST + "app.svg")
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK or image.save_png(DEST + "app.png") != OK:
		quit(1)
		return
	if OS.get_name() == "macOS":
		var folder := "res://.local/artifacts/application.iconset"
		DirAccess.make_dir_recursive_absolute(folder)
		for size in [16, 32, 128, 256, 512]:
			for density in [1, 2]:
				var frame := Image.new()
				frame.load_svg_from_string(svg, float(size * density) / 1024.0)
				var suffix := "@2x" if density == 2 else ""
				if frame.save_png("%s/icon_%dx%d%s.png" % [folder, size, size, suffix]) != OK:
					quit(1)
					return
		var result := OS.execute("/usr/bin/iconutil", ["-c", "icns", ProjectSettings.globalize_path(folder), "-o", ProjectSettings.globalize_path(DEST + "app.icns")])
		if result != 0:
			quit(result)
			return
	print("Application icons generated.")
	quit()
