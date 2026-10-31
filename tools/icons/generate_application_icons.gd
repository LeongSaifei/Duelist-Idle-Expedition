extends SceneTree
## Rasterize the editable vector mark and package native application icons.
const DEST := "res://assets/ui/icons/source/application/"
const STEM := "expedition-guild"
const ICONSET := "res://.local/artifacts/application.iconset"
var source_svg := ""

func _initialize() -> void:
	source_svg = FileAccess.get_file_as_string(DEST + STEM + ".svg")
	var master := Image.new()
	if master.load_svg_from_string(source_svg) != OK or master.get_width() != master.get_height():
		push_error("Application icon source must be a square SVG.")
		quit(1)
		return
	master.convert(Image.FORMAT_RGBA8)
	if scaled(master, 1024).save_png(DEST + STEM + ".png") != OK or not save_ico(master):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ICONSET)
	for logical_size in [16, 32, 128, 256, 512]:
		for density in [1, 2]:
			var suffix := "@2x" if density == 2 else ""
			var path := "%s/icon_%dx%d%s.png" % [ICONSET, logical_size, logical_size, suffix]
			if scaled(master, logical_size * density).save_png(path) != OK:
				quit(1)
				return
	if OS.get_name() == "macOS":
		var result := OS.execute("/usr/bin/iconutil", ["-c", "icns", ProjectSettings.globalize_path(ICONSET), "-o", ProjectSettings.globalize_path(DEST + STEM + ".icns")])
		if result != 0:
			quit(result)
			return
	print("Application PNG, ICO and Retina iconset generated; ICNS packaged on macOS.")
	quit()

func scaled(master: Image, pixels: int) -> Image:
	var frame := Image.new()
	# Rasterize each size directly from curves instead of filtering a large bitmap.
	frame.load_svg_from_string(source_svg, float(pixels) / master.get_width())
	return frame

func save_ico(master: Image) -> bool:
	# PNG-encoded ICO entries preserve RGBA on supported desktop Windows versions.
	var sizes := [16, 24, 32, 48, 64, 128, 256]
	var images: Array[PackedByteArray] = []
	for pixels in sizes:
		images.append(scaled(master, pixels).save_png_to_buffer())
	var file := FileAccess.open(DEST + STEM + ".ico", FileAccess.WRITE)
	if file == null:
		return false
	file.store_16(0)
	file.store_16(1)
	file.store_16(sizes.size())
	var offset := 6 + sizes.size() * 16
	for i in sizes.size():
		var pixels: int = sizes[i]
		file.store_8(0 if pixels == 256 else pixels)
		file.store_8(0 if pixels == 256 else pixels)
		file.store_8(0)
		file.store_8(0)
		file.store_16(1)
		file.store_16(32)
		file.store_32(images[i].size())
		file.store_32(offset)
		offset += images[i].size()
	for bytes in images:
		file.store_buffer(bytes)
	file.close()
	return true
