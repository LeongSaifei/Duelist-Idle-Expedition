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
		var atlas := load(asset["texture"]) as AtlasTexture
		check(atlas != null and atlas.atlas != null, "Atlas loads: " + asset["id"])
		if atlas == null or atlas.atlas == null:
			continue
		check(Rect2(Vector2.ZERO, atlas.atlas.get_size()).encloses(atlas.region), "Atlas within source")
		check(atlas.region.has_area() and atlas.filter_clip, "Nonempty clipped region")
		var source := atlas.atlas.get_image()
		check(source.detect_alpha() != Image.ALPHA_NONE, "Original transparent PNG")
		var r: Array = asset["region"]
		check(atlas.region == Rect2(r[0], r[1], r[2], r[3]), "Catalog region")
		var prefab := load(asset["scene"]) as PackedScene
		check(prefab != null, "Prefab loads")
		if prefab != null:
			var sprite := prefab.instantiate() as Sprite2D
			check(sprite != null, "Sprite2D prefab")
			if sprite != null:
				check(sprite.offset == Vector2(0, -atlas.region.size.y / 2.0), "Bottom-center anchor")
				check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest filter")
				check(sprite.material == null, "Uses source alpha without chroma-key material")
				sprite.free()
	check(categories == {"far": 16, "mid": 42, "near": 19, "town": 15, "deco": 6}, "All 98 intended pieces")
	check(catalog["asset_count"] == 98 and seen.size() == 98, "Catalog coverage")
	print("BACKGROUND_ASSET_TEST_COMPLETE assets=%d failures=%d" % [seen.size(), failures])
	quit(0 if failures == 0 else 1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
