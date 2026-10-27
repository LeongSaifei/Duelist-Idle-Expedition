extends SceneTree
## Global themes load before import caches exist on a fresh checkout.
## Package unchanged Chinese sources and original Ronin Latin masters.
const SIZES := [12, 14, 15, 16, 18, 24]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/fonts/runtime")
	for size in SIZES:
		var source := "res://assets/fonts/FZXIANGSU%d.TTF" % size
		var font := FontFile.new()
		var error := font.load_dynamic_font(source)
		if error != OK:
			push_error("Cannot read font source: " + source)
			quit(1)
			return
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NORMAL
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		font.oversampling = 1.0
		font.generate_mipmaps = false
		font.allow_system_fallback = true
		font.set_meta("source_file", source)
		error = ResourceSaver.save(font, "res://assets/fonts/runtime/fz_pixel_%d.res" % size, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("Cannot package font: " + source)
			quit(1)
			return
	for size in SIZES:
		var source := "res://assets/fonts/ronin/RoninUI-%d.ttf" % size
		var font := FontFile.new()
		var error := font.load_dynamic_font(source)
		if error != OK:
			push_error("Cannot read Latin source: " + source)
			quit(1)
			return
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		font.oversampling = 1.0
		font.generate_mipmaps = false
		font.allow_system_fallback = false
		font.set_meta("source_file", source)
		error = ResourceSaver.save(font, "res://assets/fonts/runtime/ronin_ui_%d.res" % size, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("Cannot package Latin font: " + source)
			quit(1)
			return
	quit()
