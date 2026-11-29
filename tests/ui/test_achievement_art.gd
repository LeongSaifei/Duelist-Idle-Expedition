extends RefCounted
const Data = preload("res://scripts/models/game_data.gd")
const Contract = preload("res://scripts/contracts/achievement_contract.gd")
const Badge = preload("res://scripts/views/codex/achievement_badge.gd")
const ROOT := "res://assets/icons/achievements/"

func run(tree: SceneTree, check: Callable) -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "manifest.json"))
	# 美术清单覆盖全部 40 条成就（24 条公开 + 16 条秘闻）；秘闻未解锁时游戏内仍仅画暗环「?」盲印。
	var all_ids: Array = []
	var secret_ids: Array = []
	for entry in Data.ACHIEVEMENTS:
		var id := str(entry.id)
		all_ids.append(id)
		if bool(entry.get("hidden", false)):
			secret_ids.append(id)
	check.call(manifest.entries.size() == all_ids.size(), "simple pixel artwork covers the complete public and secret achievement catalog")
	var distinct := {}
	var badge := Badge.new()
	tree.root.add_child(badge)
	badge.set_motion_enabled(false)
	badge.size = Vector2(64, 64)
	check.call(badge.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "achievement badges use crisp NEAREST pixel sampling")
	for id in all_ids:
		var display := UIIcons.texture_at("achievements/" + id, 50)
		var large_display := UIIcons.texture_at("achievements/" + id, 64)
		check.call(display is AtlasTexture and display.get_size() == Vector2(50, 50)
			and large_display is AtlasTexture and large_display.get_size() == Vector2(64, 64),
			"achievement has both compiled display grids: " + id)
		var texture := UIIcons.texture("achievements/" + id)
		var path := texture.resource_path if texture != null else ""
		var image := texture.get_image() if texture != null else null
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
		var original_path := str(record.original) if str(record.original).begins_with("res://") else ROOT + str(record.original)
		var original_ok: bool = (not FileAccess.file_exists(original_path)) or FileAccess.get_sha256(original_path) == record.original_sha256
		check.call(digest == record.sha256 and original_ok,
			"compiled icon and untouched generated original match their inventory: " + id)
		var is_secret := secret_ids.has(id)
		badge.apply_state(id, Contract.PlaqueState.CLAIMED, is_secret)
		check.call(badge.secret == is_secret and badge.is_unlocked() and badge.artwork_rect().size == Vector2(64, 64), "every icon uses the full display area without snapping down to a smaller icon: " + id)
		distinct[digest] = true
	check.call(distinct.size() == all_ids.size(), "every public and secret achievement has a distinct simple image")
	check.call(not secret_ids.is_empty() and secret_ids.all(func(id): return Badge.ARTWORK.has(id) and Badge.DESIGNS.has(id)), "all secret achievements have dedicated unlocked pixel artwork and accent metadata")
	badge.apply_state(String(secret_ids[0]), Contract.PlaqueState.MASKED, true)
	check.call(badge.secret and badge.is_masked() and not badge.is_unlocked() and badge.artwork_rect().size == Vector2(64, 64), "a locked secret draws its blind ? seal instead of leaking its icon")
	badge.apply_state(String(secret_ids[0]), Contract.PlaqueState.CLAIMED, true)
	check.call(badge.secret and badge.is_unlocked() and not badge.is_masked() and not badge.is_processing(), "an unlocked secret reveals its dedicated icon without continuous idle processing")
	badge.free()
