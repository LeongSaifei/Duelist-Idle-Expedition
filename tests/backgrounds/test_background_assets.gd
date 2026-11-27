extends SceneTree

var failures := 0


func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/backgrounds/metadata/catalog.json"))
	var seen := {}
	var categories := {}
	for asset in catalog["assets"]:
		check(not seen.has(asset["id"]), "Unique ID: " + asset["id"])
		seen[asset["id"]] = true
		var category: String = asset["id"].get_slice("/", 0)
		categories[category] = categories.get(category, 0) + 1
		var animated := load(asset["animation"]) as AnimatedTexture
		check(animated != null and animated.frames >= 3, "AnimatedTexture loads: " + asset["id"])
		if animated == null:
			continue
		var first := animated.get_frame_texture(0)
		check(first != null, "First frame loads: " + asset["id"])
		if first != null:
			var img := first.get_image()
			check(img.detect_alpha() != Image.ALPHA_NONE, "Transparent PNG frame: " + asset["id"])
			var r: Array = asset["region"]
			check(first.get_size() == Vector2(r[2], r[3]), "Catalog dimensions: " + asset["id"])
		var prefab := load(asset["scene"]) as PackedScene
		check(prefab != null, "Prefab loads: " + asset["id"])
		if prefab != null:
			var sprite := prefab.instantiate() as Sprite2D
			check(sprite != null, "Sprite2D prefab: " + asset["id"])
			if sprite != null and first != null:
				check(sprite.offset == Vector2(0, -first.get_height() / 2.0), "Bottom-center anchor: " + asset["id"])
				check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest filter: " + asset["id"])
				check(sprite.material == null, "Uses source alpha without chroma-key material: " + asset["id"])
				sprite.free()
	check(categories == {"far": 11, "mid": 13, "near": 6, "town": 8, "deco": 5}, "All 43 active runtime scenery pieces")
	check(catalog["asset_count"] == 43 and seen.size() == 43, "Catalog coverage")
	print("BACKGROUND_ASSET_TEST_COMPLETE assets=%d failures=%d" % [seen.size(), failures])
	quit(0 if failures == 0 else 1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
