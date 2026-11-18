extends RefCounted
const Data = preload("res://scripts/models/game_data.gd")
const Badge = preload("res://scripts/views/achievement_badge.gd")
const ROOT := "res://assets/ui/icons/source/achievements/"

func run(tree: SceneTree, check: Callable) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "manifest.json"))
	# 美术清单只覆盖**公开**成就。秘闻刻意不进清单：
	# 图标文件名 `<id>.png` 本身就是剧透，八张图一摆出来，名字全泄了。
	var public_ids: Array = []
	var secret_ids: Array = []
	for entry in Data.ACHIEVEMENTS:
		if bool(entry.get("hidden", false)):
			secret_ids.append(str(entry.id))
		else:
			public_ids.append(str(entry.id))
	check.call(manifest.entries.size() == public_ids.size(), "simple pixel artwork covers the complete public achievement catalog")
	var distinct := {}
	var badge := Badge.new()
	tree.root.add_child(badge)
	badge.set_motion_enabled(false)
	badge.size = Vector2(64, 64)
	for id in public_ids:
		var path: String = Badge.ARTWORK[id].resource_path
		var image := Image.load_from_file(path)
		var record: Dictionary = manifest.entries[id]
		check.call(path == ROOT + str(record.file) and image != null and not image.is_empty(), "simple achievement icon loads: " + id)
		if image == null or image.is_empty():
			continue
		check.call(image.get_size() == Vector2i(96, 96), "all achievement icons share the same high-density 96px canvas: " + id)
		var rect := image.get_used_rect()
		check.call(maxi(rect.size.x, rect.size.y) == 80 and rect.position.x >= 8 and rect.position.y >= 8 and rect.end.x <= 88 and rect.end.y <= 88,
			"visible subject extent and transparent margins are consistent: " + id)
		check.call((Vector2(rect.position) + Vector2(rect.size) / 2.0 - Vector2(48, 48)).length() <= 0.71, "visible subject is optically centered to the nearest pixel: " + id)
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
		check.call(not badge.secret and badge.artwork_rect().size == Vector2(64, 64), "every icon uses the full display area without snapping down to a smaller icon: " + id)
		distinct[digest] = true
	check.call(distinct.size() == public_ids.size(), "every public achievement has a distinct simple image")
	# 秘闻：没有美术文件，只能画封印；未解锁时也不能借用别人的图。
	var leaked: Array = []
	for id in secret_ids:
		if Badge.ARTWORK.has(id) or manifest.entries.has(id):
			leaked.append(id)
	check.call(not secret_ids.is_empty() and leaked.is_empty(), "secret achievements never enter the art manifest (%s)" % ", ".join(leaked))
	check.call(secret_ids.all(func(id): return not Badge.DESIGNS.has(id)), "secret achievements never borrow a public badge design")
	badge.configure(String(secret_ids[0]), false, true)
	check.call(badge.secret and not badge.unlocked and badge.artwork_rect().size == Vector2(64, 64), "a locked secret draws its own seal instead of an icon")
	badge.configure(String(secret_ids[0]), true, true)
	check.call(badge.secret and badge.unlocked, "an unlocked secret keeps the seal and drops the lock")
	badge.free()
