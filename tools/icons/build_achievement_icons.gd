extends SceneTree
## Compile generated originals into one shared pixel grid; never modifies originals.
const ROOT := "res://assets/ui/icons/source/achievements/"
const SOURCE_ROOT := "res://archive/sources/ui/icons/achievements/"
const CANVAS := 96
const SUBJECT := 80
const PALETTE := [Color("202a2e"), Color("393c39"), Color("42616a"), Color("799695"),
	Color("ad853c"), Color("d4ad61"), Color("f1e3bb"), Color("a94c3d"),
	Color("d26947"), Color("76513b"), Color("ae7c52")]

func _initialize() -> void:
	var sample := OS.get_cmdline_user_args().has("--sample")
	if sample:
		DirAccess.make_dir_recursive_absolute("res://.local/artifacts")
	var prompt_set: Dictionary = {"entries": [{"id": "level_10", "name": "独当一面"}]} if sample else JSON.parse_string(FileAccess.get_file_as_string(SOURCE_ROOT + "prompts.json"))
	var inventory := {"generator": "built-in image_gen", "pipeline": "tools/icons/build_achievement_icons.gd",
		"transparent_background": true, "canvas_size": CANVAS, "subject_extent": SUBJECT,
		"display_size": 48, "palette": [], "entries": {}}
	for color in PALETTE:
		inventory.palette.append(color.to_html(false))
	for entry in prompt_set.entries:
		var original_path := SOURCE_ROOT + "originals/" + str(entry.id) + ".png"
		var original := Image.load_from_file(original_path)
		if original == null or original.is_empty():
			push_error("Missing generated original: " + original_path)
			quit(1)
			return
		var image := original.get_region(original.get_used_rect())
		_fit(image, SUBJECT * 2)
		_quantize(image)
		_remove_specks(image)
		image = image.get_region(image.get_used_rect())
		_fit(image, SUBJECT)
		# Nearest downsampling can miss a one-pixel extreme; recenter the actual
		# opaque silhouette, then finish at precisely the shared subject extent.
		for attempt in 3:
			image = image.get_region(image.get_used_rect())
			if maxi(image.get_width(), image.get_height()) == SUBJECT:
				break
			_fit(image, SUBJECT)
		var occupied := image.get_used_rect()
		image = image.get_region(occupied)
		if maxi(image.get_width(), image.get_height()) != SUBJECT:
			push_error("Cannot normalize subject extent: " + str(entry.id))
			quit(1)
			return
		var result := Image.create(CANVAS, CANVAS, false, Image.FORMAT_RGBA8)
		result.fill(Color.TRANSPARENT)
		var origin := Vector2i((CANVAS - image.get_width()) / 2, (CANVAS - image.get_height()) / 2)
		result.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), origin)
		var path := "res://.local/artifacts/achievement-simple-sample.png" if sample else ROOT + str(entry.id) + ".png"
		if result.save_png(path) != OK:
			quit(1)
			return
		inventory.entries[entry.id] = {"name": entry.name, "file": str(entry.id) + ".png",
			"width": CANVAS, "height": CANVAS, "sha256": FileAccess.get_sha256(path),
			"content_rect": [origin.x, origin.y, image.get_width(), image.get_height()],
			"original": SOURCE_ROOT + "originals/" + str(entry.id) + ".png", "original_sha256": FileAccess.get_sha256(original_path),
			"original_width": original.get_width(), "original_height": original.get_height()}
	if sample:
		print("ACHIEVEMENT_SAMPLE_BUILT canvas=96 subject=80")
		quit()
		return
	var file := FileAccess.open(ROOT + "manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(inventory, "\t"))
	print("ACHIEVEMENT_ICONS_BUILT count=%d canvas=%d subject=%d colors=%d" % [inventory.entries.size(), CANVAS, SUBJECT, PALETTE.size()])
	quit()

func _fit(image: Image, extent: int) -> void:
	var factor := float(extent) / maxi(image.get_width(), image.get_height())
	image.resize(maxi(1, roundi(image.get_width() * factor)), maxi(1, roundi(image.get_height() * factor)), Image.INTERPOLATE_NEAREST)

## Disconnected 1–3px export artifacts are not part of the badge silhouette.
## Work on the compiled image only; generated originals remain untouched.
func _remove_specks(image: Image) -> void:
	var seen := PackedByteArray()
	seen.resize(image.get_width()*image.get_height())
	for y in image.get_height():
		for x in image.get_width():
			var index := y*image.get_width()+x
			if seen[index] or image.get_pixel(x,y).a<.5:continue
			var component: Array[Vector2i]=[Vector2i(x,y)]
			seen[index]=1
			var cursor:=0
			while cursor<component.size():
				var at:=component[cursor];cursor+=1
				for dy in range(-1,2):
					for dx in range(-1,2):
						var next:=at+Vector2i(dx,dy)
						if next.x<0 or next.y<0 or next.x>=image.get_width() or next.y>=image.get_height():continue
						var key:=next.y*image.get_width()+next.x
						if seen[key] or image.get_pixelv(next).a<.5:continue
						seen[key]=1;component.append(next)
			if component.size()<=3:
				for at in component:image.set_pixelv(at,Color.TRANSPARENT)

func _quantize(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a < 0.5:
				image.set_pixel(x, y, Color.TRANSPARENT)
				continue
			var selected: Color = PALETTE[0]
			var distance := INF
			for color in PALETTE:
				var delta := Vector3(pixel.r - color.r, pixel.g - color.g, pixel.b - color.b).length_squared()
				if delta < distance:
					distance = delta
					selected = color
			image.set_pixel(x, y, selected)
