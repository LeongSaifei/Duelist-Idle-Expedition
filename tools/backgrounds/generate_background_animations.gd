extends SceneTree
## Generated art supplies moving details; the original atlas supplies all architecture.
const Paths = preload("res://scripts/backgrounds/background_paths.gd")
const ITEMS := ["town/row_house", "town/cloth_shop", "town/tea_shop", "town/plaster_storehouse", "town/forge"]
const CLOTH_CROPS := [Rect2i(600, 180, 102, 38), Rect2i(600, 430, 108, 39), Rect2i(600, 680, 102, 39), Rect2i(594, 895, 108, 33)]
const FIRE_CROPS := [Rect2i(250, 342, 135, 126), Rect2i(961, 342, 135, 126), Rect2i(250, 900, 135, 126), Rect2i(961, 900, 135, 126)]

func _initialize() -> void:
	var asset_id := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--asset="):
			asset_id = arg.trim_prefix("--asset=")
	if asset_id.is_empty():
		_generate_seed()
	preload("res://tools/backgrounds/background_ambient_builder.gd").new().generate("--town-only" in OS.get_cmdline_user_args(), asset_id)
	quit()

func _generate_seed() -> void:
	var town := Image.load_from_file(Paths.ORIGINALS + "town_01.png")
	var forge := Image.load_from_file(Paths.ORIGINALS + "town_02.png")
	var cloth_art := Image.load_from_file(Paths.SOURCE + "town_01-generated.png")
	var fire_art := Image.load_from_file(Paths.SOURCE + "forge-generated.png")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Paths.SEEDS + "town_01"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Paths.SEEDS + "town_02"))
	for i in 4:
		var town_frame := town.duplicate() as Image
		# Blue-only extraction excludes model-generated walls and woodwork.
		_curtain(town_frame, cloth_art, CLOTH_CROPS[i], Rect2i(610, 346, 121, 59))
		_curtain(town_frame, cloth_art, CLOTH_CROPS[i], Rect2i(976, 321, 122, 22))
		var warmth: float = [0.60, 0.72, 0.64, 0.52][i]
		_light(town_frame, Rect2i(156, 197, 149, 59), warmth)
		_light(town_frame, Rect2i(103, 356, 125, 74), warmth)
		_light(town_frame, Rect2i(1510, 227, 7, 38), warmth)
		_light(town_frame, Rect2i(1523, 227, 7, 38), warmth)
		_light(town_frame, Rect2i(1536, 227, 6, 38), warmth)
		assert(town_frame.save_png(Paths.SEEDS + "town_01/%03d.png" % i) == OK)
		var forge_frame := forge.duplicate() as Image
		var patch := fire_art.get_region(FIRE_CROPS[i])
		patch.resize(78, 73, Image.INTERPOLATE_NEAREST)
		# Replace only the orange furnace interior, behind the original hearth rim.
		for y in 73:
			for x in 78:
				var point := Vector2i(942 + x, 218 + y)
				var base := forge.get_pixelv(point)
				var ink := patch.get_pixel(x, y)
				if base.a > 0.99 and base.r > base.g * 1.20 and base.r > 0.20 and ink.a > 0.99:
					ink.a = base.a
					forge_frame.set_pixelv(point, ink)
		assert(forge_frame.save_png(Paths.SEEDS + "town_02/%03d.png" % i) == OK)
	for id in ITEMS:
		_write_texture(id)
	print("BACKGROUND_ANIMATIONS generated: 5 assets, 4 frames, original atlas dimensions preserved")

func _curtain(frame: Image, art: Image, crop: Rect2i, target: Rect2i) -> void:
	var patch := art.get_region(crop)
	patch.resize(target.size.x, target.size.y, Image.INTERPOLATE_NEAREST)
	for y in target.size.y:
		for x in target.size.x:
			var p := target.position + Vector2i(x, y)
			var base := frame.get_pixelv(p)
			var ink := patch.get_pixel(x, y)
			# Keep wood and lattice untouched, even within the local patch bounds.
			if base.a < 0.99 or base.r > 0.21 or base.g > 0.23 or base.b > 0.32:
				continue
			if ink.a > 0.99 and ink.b > ink.r * 1.08 and ink.b > ink.g * 1.015 and ink.b > 0.09 and ink.b < 0.38:
				ink.a = base.a
				frame.set_pixelv(p, ink)
			elif base.b > base.r * 1.08 and base.b > base.g * 1.015:
				var background := Color("171c1b")
				background.a = base.a
				frame.set_pixelv(p, background)

func _light(frame: Image, rect: Rect2i, strength: float) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var ink := frame.get_pixel(x, y)
			if ink.a > 0.99 and maxf(ink.r, maxf(ink.g, ink.b)) < 0.18:
				frame.set_pixel(x, y, ink.lerp(Color("d79139"), strength))

func _write_texture(id: String) -> void:
	var original := load(Paths.STATIC + id + ".tres") as AtlasTexture
	var sheet := "town_02" if id.ends_with("forge") else "town_01"
	var folder := Paths.FRAMES + id + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var text := '[gd_resource type="AnimatedTexture" load_steps=5 format=3]\n\n'
	for i in 4:
		# AnimatedTexture proxies require standalone textures; AtlasTexture regions
		# are ignored by the renderer when used as frames of an AnimatedTexture.
		var image := Image.load_from_file(Paths.SEEDS + "%s/%03d.png" % [sheet, i])
		assert(image.get_region(Rect2i(original.region)).save_png(folder + "%03d.png" % i) == OK)
		text += '[ext_resource type="Texture2D" path="%s%03d.png" id="frame_%d"]\n' % [folder, i, i]
	text += '\n[resource]\nresource_name = "%s · ambient loop"\nframes = 4\nspeed_scale = 1.0\n' % original.resource_name
	for i in 4:
		text += 'frame_%d/texture = ExtResource("frame_%d")\n' % [i, i]
		text += 'frame_%d/duration = %.6f\n' % [i, 1.0 / (6.0 if sheet == "town_02" else 4.0)]
	var path := Paths.TEXTURES + id + ".tres"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	FileAccess.open(path, FileAccess.WRITE).store_string(text)
