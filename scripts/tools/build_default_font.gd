extends SceneTree
## Run with Godot --headless --path . --script scripts/tools/build_default_font.gd.
## BDF has no resource importer; FontFile can read it through FreeType.
const SOURCE := "res://assets/fonts/ark-pixel-10px-monospaced-zh_hans.bdf"
const OUTPUT := "res://assets/fonts/default_font.res"

func _initialize() -> void:
	var font := FontFile.new()
	var error := font.load_dynamic_font(SOURCE)
	if error != OK:
		push_error("Cannot load default font: " + error_string(error))
		quit(1)
		return
	font.fixed_size = 10
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.generate_mipmaps = false
	font.allow_system_fallback = true
	# An explicit fallback follows the requested UI size. Implicit fallback on
	# a fixed-size bitmap font otherwise stays at 10px next to enlarged glyphs.
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	fallback.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	fallback.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.fallbacks = [fallback]
	error = ResourceSaver.save(font, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Cannot save default font: " + error_string(error))
	quit(0 if error == OK else 1)
