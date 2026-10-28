extends RefCounted
const Data = preload("res://scripts/models/game_data.gd")
const Badge = preload("res://scripts/views/achievement_badge.gd")
const ROOT := "res://assets/ui/icons/source/achievements/"

func run(tree: SceneTree, check: Callable) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "manifest.json"))
	check.call(manifest.entries.size() == Data.ACHIEVEMENTS.size(), "simple pixel artwork covers the complete achievement catalog")
	var distinct := {}
	var badge := Badge.new()
	tree.root.add_child(badge)
	badge.set_motion_enabled(false)
	badge.size = Vector2(64, 64)
	for entry in Data.ACHIEVEMENTS:
		var id := str(entry.id)
		var path: String = Badge.ARTWORK[id].resource_path
		var image := Image.load_from_file(path)
		var record: Dictionary = manifest.entries[id]
		check.call(path == ROOT + str(record.file) and image != null and not image.is_empty(), "simple achievement icon loads: " + id)
		if image == null or image.is_empty():
			continue
		check.call(image.get_size() == Vector2i(32, 32), "all achievement icons share the same 32px canvas: " + id)
		var rect := image.get_used_rect()
		check.call(maxi(rect.size.x, rect.size.y) == 24 and rect.position.x >= 4 and rect.position.y >= 4 and rect.end.x <= 28 and rect.end.y <= 28,
			"visible subject extent and transparent margins are consistent: " + id)
		check.call((Vector2(rect.position) + Vector2(rect.size) / 2.0 - Vector2(16, 16)).length() <= 0.71, "visible subject is optically centered to the nearest pixel: " + id)
		var colors := {}
		var binary_alpha := true
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x, y)
				binary_alpha = binary_alpha and (pixel.a == 0.0 or pixel.a == 1.0)
				if pixel.a > 0:
					colors[pixel.to_html(false)] = true
		check.call(binary_alpha and colors.size() <= manifest.palette.size() and colors.keys().all(func(color): return manifest.palette.has(color)),
			"simple icons use crisp alpha and the shared limited palette: " + id)
		var digest := FileAccess.get_sha256(path)
		check.call(digest == record.sha256 and FileAccess.get_sha256(ROOT + str(record.original)) == record.original_sha256,
			"compiled icon and untouched generated original match their inventory: " + id)
		badge.configure(id, true)
		check.call(badge.artwork_rect().size == Vector2(64, 64), "every icon uses the same exact two-times pixel scale: " + id)
		distinct[digest] = true
	check.call(distinct.size() == Data.ACHIEVEMENTS.size(), "every achievement has a distinct simple image")
	badge.free()
